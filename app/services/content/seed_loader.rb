require "yaml"

module Content
  # Imports data/grammar/seed_sentences.yaml into the exercises pool (AC-10). Idempotent: keyed by (source "seed", source_ref = seed id).
  # Every seed is recomputed through the validator pipeline (the Inflector is the source of truth); a seed whose declared answers or
  # tags disagree with the engine is reported and not loaded.
  class SeedLoader
    Result = Struct.new(:created, :updated, :unchanged, :failed, keyword_init: true) do
      def ok? = failed.empty?
      def to_h = { created: created, updated: updated, unchanged: unchanged, failed: failed.size }
    end

    # Exact-digest and same-visible-text dedup only (the first seed stays, a later one with the same text is reported as duplicate_text); near-duplicate and quota rules are checked on seeds by grammar:check.
    class DigestView
      def initialize(view) = @view = view
      def digest?(digest) = @view.digest?(digest)
      def text_digest?(digest, rc_code = nil) = @view.text_digest?(digest, rc_code)
      def items_for_rc(_code) = []
      def frame_counts(_code) = {}
    end

    COMPARED = %i[sentence_before sentence_after chips gap answers token_info head_lemma lemmas domain register cefr tier trap trigger_key
                  trigger_text_de frame_id normalized_digest primary_rule_context_id sentence_key].freeze

    def self.load!(path = nil, registry: Grammar::Registry.current) = new(registry: registry, path: path).load!

    def initialize(registry: Grammar::Registry.current, path: nil)
      @registry = registry
      @full_bank = path.nil?
      @seeds = path ? Grammar::SeedSentences.new(YAML.safe_load_file(path, aliases: true)) : registry.seeds
    end

    def load!
      res = Result.new(created: 0, updated: 0, unchanged: 0, failed: [])
      existing = ::Exercise.where(source: "seed").index_by(&:source_ref)
      @seeds.all.each do |seed|
        row = existing[seed.id]
        candidate = candidate_for(seed)
        ctx = Validators::Context.new(registry: @registry, source: :seed, view: row ? Validators::EmptyView.new : DigestView.new(PoolView.new))
        report = Validators::Pipeline.run(candidate, ctx)
        unless report.ok?
          res.failed << { id: seed.id, reason: report.reason, details: report.failure&.details }
          next
        end
        row ? update(row, candidate, report, res) : create(seed, candidate, report, res)
      rescue Pool::Duplicate
        res.failed << { id: seed.id, reason: "duplicate" }
      end
      retire_removed(existing)
      retire_listed
      res
    end

    RETIRED_FILE = "data/grammar/retired_sentences.yaml".freeze

    # Sentences listed in data/grammar/retired_sentences.yaml (by source_ref) leave circulation in every database that loads the full bank.
    def retire_listed
      return unless @full_bank

      file = Rails.root.join(RETIRED_FILE)
      return unless file.exist?

      refs = Array(YAML.safe_load_file(file)["retired"]).filter_map { |e| e["source_ref"].presence }
      ::Exercise.where(source_ref: refs).where.not(status: "retired").update_all(status: "retired", retired_at: Time.current) if refs.any?
    end

    # A seed that left the bank (for example an illogical sentence the linguist removed) must also leave circulation in an existing database.
    # Only the full bank decides this; a subset load (tests, previews) never retires anything.
    def retire_removed(existing)
      return unless @full_bank

      gone = existing.except(*@seeds.all.map(&:id)).values.reject { |row| row.status == "retired" }
      ::Exercise.where(id: gone.map(&:id)).update_all(status: "retired") if gone.any?
    end
    private :retire_removed

    def self.candidate_for(seed)
      cue = seed.number_forced_by || {}
      Candidate.new(sentence_before: seed.sentence_before, sentence_after: seed.sentence_after, gap: seed.gap, claimed_answers: seed.answers,
                    trigger: seed.trigger, lemmas: seed.lemmas, frame_id: seed.frame, claimed_rc_codes: seed.rc, number_cue: cue, cefr: seed.cefr,
                    domain: seed.domain, register: seed.register, claimed_primary: seed.primary, source_meta: { "seed" => seed.id })
    end

    private

    def candidate_for(seed) = self.class.candidate_for(seed)

    def extra
      { "verified" => true, "verified_by" => "linguist+inflector", "source" => "seed" }
    end

    def create(seed, candidate, report, res)
      Pool.insert!(candidate, report, source: :seed, source_ref: seed.id, spec: { "seed" => seed.id, "frame" => seed.frame }, extra_results: extra, unverified: false)
      res.created += 1
    end

    def update(row, candidate, report, res)
      d = report.derived
      rcs = ::RuleContext.where(code: d[:rc_codes]).index_by(&:code)
      attrs = {
        sentence_before: candidate.sentence_before, sentence_after: candidate.sentence_after, chips: d[:chips], gap: d[:gap], answers: d[:answers],
        token_info: d[:token_info], head_lemma: d[:head_lemma], lemmas: candidate.lemmas, domain: candidate.domain, register: candidate.register,
        cefr: candidate.cefr, tier: d[:tier], trap: d[:trap], trigger_key: "#{candidate.trigger['kind']}:#{candidate.trigger['id']}"[0, 80],
        trigger_text_de: candidate.trigger["text_de"].to_s.presence, frame_id: d[:frame_id], normalized_digest: d[:digest], sentence_key: Pool.sentence_key(candidate.sentence_before, d[:answers].first, candidate.sentence_after),
        primary_rule_context_id: rcs.fetch(d[:primary_rc]).id
      }
      tags = d[:rc_codes].to_h { |code| [ code, d[:by_token].select { |_i, codes| codes.include?(code) }.keys.sort ] }
      current_tags = row.exercise_rule_contexts.includes(:rule_context).to_h { |e| [ e.rule_context.code, e.slots ] }
      if COMPARED.all? { |k| row.public_send(k) == attrs[k] } && tags == current_tags
        res.unchanged += 1
        return
      end

      ::Exercise.transaction do
        row.update!(attrs.merge(content_version: row.content_version + 1, points_band: rcs.fetch(d[:primary_rc]).points_band))
        ::ExerciseRuleContext.where(exercise_id: row.id).delete_all
        tags.each do |code, slots|
          ::ExerciseRuleContext.create!(exercise: row, rule_context: rcs.fetch(code), role: code == d[:primary_rc] ? "primary" : "secondary", slots: slots)
        end
      end
      res.updated += 1
    rescue ActiveRecord::RecordInvalid => e
      # Another stored exercise already has this sentence (same digest): keep that one and go on, instead of aborting the whole seed
      # (2026-12-09: "Normalized digest ist bereits vergeben" stopped bin/dev's preparation).
      raise unless e.record.errors.of_kind?(:normalized_digest, :taken)

      res.failed << { id: row.try(:seed_id) || row.public_id, reason: "duplicate" }
    end
  end
end
