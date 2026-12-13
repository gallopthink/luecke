module Content
  # Writes validated candidates into the exercises pool and manages their lifecycle (docs/02-architecture.md 4.1, 6.7).
  module Pool
    class Duplicate < StandardError; end
    class UnknownRuleContext < StandardError; end

    # Stages after which the answer key exists, so a rejected candidate is "structurally valid" and inspectable (AC-25).
    STORABLE_REJECTIONS = %w[ambiguity frame_quota second_pass dedup].freeze

    module_function

    # Canonical digest of the sentence as the learner sees it, gap marker included.
    # Digest of the FILLED sentence: two exercises cut from one sentence share it, so the selector can keep the learner from seeing it twice.
    def sentence_key(before, answer, after) = Digest::SHA256.hexdigest(TextNormalizer.digest_text(before, answer, after))

    def text_digest(before, after) = Digest::SHA256.hexdigest(TextNormalizer.digest_text(before, "___", after))

    # Inserts an exercise. A passing report becomes `active`; a failed one that got as far as an answer key is kept as
    # `rejected` (never served) so its reasons can be inspected. Returns nil when the failure is too early to store.
    # Raises Duplicate when the digest already exists.
    def insert!(candidate, report, run: nil, source: nil, source_ref: nil, spec: nil, status: nil, extra_results: {}, unverified: nil, now: Time.current)
      d = report.derived
      ok = report.ok?
      return nil unless ok || (d[:answers] && d[:digest] && STORABLE_REJECTIONS.include?(report.failure&.name) && %w[duplicate duplicate_text].exclude?(report.failure.reason))
      raise Duplicate, d[:digest] if ::Exercise.exists?(normalized_digest: d[:digest])
      raise Duplicate, "text:#{d[:text_digest]}" if d[:text_digest] && PoolView.new.text_digest?(d[:text_digest], d[:primary_rc])

      source ||= run&.provider_claude? ? :claude : :mock
      rcs = ::RuleContext.where(code: d[:rc_codes]).index_by(&:code)
      missing = d[:rc_codes] - rcs.keys
      raise UnknownRuleContext, "run grammar:sync first (missing #{missing.join(', ')})" if missing.any?

      primary = rcs.fetch(d[:primary_rc])
      status ||= ok ? "active" : "rejected"
      ex = nil
      ::Exercise.transaction do
        ex = ::Exercise.create!(
          status: status, source: source.to_s, source_ref: source_ref, frame_id: d[:frame_id], sentence_before: candidate.sentence_before,
          sentence_after: candidate.sentence_after.to_s, chips: d[:chips], gap: d[:gap], answers: d[:answers], token_info: d[:token_info],
          head_lemma: d[:head_lemma], lemmas: candidate.lemmas, domain: candidate.domain, register: candidate.register, cefr: candidate.cefr,
          tier: d[:tier], trap: d[:trap], trigger_key: "#{candidate.trigger['kind']}:#{candidate.trigger['id']}"[0, 80],
          trigger_text_de: trigger_text(candidate), primary_rule_context_id: primary.id, points_band: primary.points_band,
          normalized_digest: d[:digest], text_digest: d[:text_digest], sentence_key: sentence_key(candidate.sentence_before, d[:answers].first, candidate.sentence_after.to_s), spec: spec&.to_h, validator_results: validator_results(report, candidate).merge(extra_results), unverified: unverified.nil? ? (d[:unverified] ? true : false) : unverified,
          generation_run_id: run&.id, activated_at: status == "active" ? now : nil
        )
        d[:rc_codes].each do |code|
          slots = d[:by_token].select { |_i, codes| codes.include?(code) }.keys.sort
          ::ExerciseRuleContext.create!(exercise: ex, rule_context: rcs.fetch(code), role: code == d[:primary_rc] ? "primary" : "secondary", slots: slots)
        end
      end
      ex
    rescue ActiveRecord::RecordNotUnique
      raise Duplicate, d[:digest]
    rescue ActiveRecord::RecordInvalid => e
      # the model's own uniqueness check ("Normalized digest ist bereits vergeben"): a duplicate too, never a crash (it stopped the
      # Render boot in a loop, 2026-12-07)
      raise Duplicate, d[:digest] if e.record.errors.of_kind?(:normalized_digest, :taken) || e.record.errors.of_kind?(:sentence_key, :taken)

      raise
    end

    def validator_results(report, candidate)
      h = report.to_h
      h["number_cue"] = candidate.number_cue if candidate.number_cue
      h["family_frame"] = report.derived[:frame_id].to_s.start_with?("llm:")
      h
    end

    # Active exercises of a rule-context that a user may be served: not reported by that user. Selection is the Selector's job.
    def servable(rc:, user: nil, cefr: nil, tier: nil, domain: nil, exclude_ids: nil)
      rc_id = rc.is_a?(::RuleContext) ? rc.id : ::RuleContext.where(code: rc).pick(:id)
      scope = ::Exercise.status_active.where(primary_rule_context_id: rc_id || -1)
      scope = scope.where(cefr: cefr) if cefr
      scope = scope.where(tier: tier) if tier
      scope = scope.where(domain: domain) if domain
      scope = scope.where.not(id: exclude_ids) if exclude_ids.present?
      if user
        reported = ::ErrorReport.where(user_id: user.id, counted: true, kind: "sentence").select(:exercise_id)
        scope = scope.where.not(id: reported)
      end
      scope
    end

    # Servable items the user has not answered yet.
    def supply(rc, user)
      scope = servable(rc: rc, user: user)
      scope = scope.where.not(id: ::Attempt.where(user_id: user.id).select(:exercise_id)) if user
      scope.count
    end

    def flag!(exercise, now: Time.current)
      return exercise unless exercise.status_active?

      exercise.update!(status: "flagged", flagged_at: now)
      exercise
    end

    def reactivate!(exercise, now: Time.current)
      exercise.update!(status: "active", flagged_at: nil, retired_at: nil, activated_at: exercise.activated_at || now)
      exercise
    end

    def retire!(exercise, now: Time.current)
      exercise.update!(status: "retired", retired_at: now)
      exercise
    end

    # Retires every later row that shares its visible text with an earlier live row of the same primary rule-context (seeds first, then the oldest). Returns the number retired.
    # For pools filled before the duplicate_text rule existed (QA D-5).
    # A mock exercise is rendered from a frame template. When the template changes (a nonsensical sentence was reworded) the stored rows
    # still show the old wording; they are retired when a literal part of the CURRENT template is missing from the stored sentence.
    def retire_stale_mock!(registry: Grammar::Registry.current, now: Time.current)
      retired = 0
      ::Exercise.where(source: "mock", status: PoolView::LIVE).where.not(frame_id: nil).find_each do |e|
        frame = registry.frames.find(e.frame_id)
        (retire!(e, now: now) && (retired += 1); next) unless frame # the frame was renamed or removed
        literals = frame.text.to_s.gsub("___", "\u0000").split(/\{[^}]*\}|\u0000/).map(&:strip).reject(&:empty?)
        text = [ e.sentence_before, Array(e.answers).first, e.sentence_after ].join(" ")
        # rows from before the tail audit ("…, denn er ist sehr schön" next to "keinen Stuhl") are retired too, and so are rows that still carry a
        # tail clause their frame no longer has (", die schon lange im Team arbeitet,": removed 2026-11-30, the number is shown as a label)
        next if literals.all? { |l| text.include?(l) } && !TailAudit.bland_problem(text) && !negated_praise?(e) && !dropped_tail?(frame, text, registry)

        retire!(e, now: now) && (retired += 1)
      end
      retired
    end

    # A full pool never instantiates a frame added later, so a new template would sit unused forever. For every rule-context with frames that have
    # no row at all (any status), retire a few never-served mock rows of its most-used frames (at most REBALANCE_MAX); the refill that follows
    # (MockFiller, least-used frame first) then lands on the new frames. Returns the rule-context codes it made room in.
    REBALANCE_MAX = 6

    def rebalance_frames!(registry: Grammar::Registry.current, now: Time.current)
      touched = []
      ::RuleContext.active.find_each do |rc|
        info = registry.taxonomy.rc(rc.code) or next
        lvl = Grammar::Data::CEFR.index(info.cefr)
        frames = registry.frames.for_rc(rc.code).select { |f| Grammar::Data::CEFR.index(f.cefr) <= lvl + 1 }
        rows = ::Exercise.where(primary_rule_context_id: rc.id).where.not(frame_id: nil)
        known = rows.distinct.pluck(:frame_id).to_set
        missing = frames.reject { |f| known.include?(f.id) }
        next if missing.empty?

        live = rows.where(source: "mock", status: PoolView::LIVE, served_count: 0).to_a
        by_frame = live.group_by(&:frame_id)
        victims = live.sort_by { |e| [ -by_frame[e.frame_id].size, -e.id ] }.first([ missing.size, REBALANCE_MAX ].min)
        victims.each { |e| retire!(e, now: now) }
        touched << rc.code if victims.any?
      end
      touched
    end

    # Corpus rows whose case is right but whose "Warum dieser Kasus?" names the wrong reason (owner audit 2026-11-28): the object of a
    # participle after "haben" ("Ich habe den Zug verpasst"), a time adverbial ("Sie trinkt jeden Tag Tee"), a separable verb ("Er nahm den Job
    # an" is annehmen). The importer skips these now; rows imported before are retired. Also fixes "Das objekt" (String#capitalize) in stored texts.
    TYPO_SENTENCES = [ "ist wert ist" ].freeze # broken source sentences found in the audit

    def retire_corpus_misreads!(now: Time.current)
      ex = Corpus::Extractor
      ::Exercise.where(source: "corpus").where("trigger_text_de LIKE ?", "%: Das objekt %").update_all("trigger_text_de = REPLACE(trigger_text_de, ': Das objekt ', ': Das Objekt ')")
      ::Exercise.where(source: "corpus").where("trigger_text_de LIKE ?", "%: Die person %").update_all("trigger_text_de = REPLACE(trigger_text_de, ': Die person ', ': Die Person ')")
      retired = 0
      TYPO_SENTENCES.each { |t| ::Exercise.where(source: "corpus", status: PoolView::LIVE).where("sentence_after LIKE ?", "%#{t}%").find_each { |e| retire!(e, now: now) && (retired += 1) } }
      ::Exercise.where(source: "corpus", status: PoolView::LIVE).where("trigger_key LIKE 'verb:%' OR trigger_key IN (?)", ex::ZU_CONJ.map { |w| "prep:#{w}" }).find_each do |e|
        gap = e.gap.is_a?(String) ? JSON.parse(e.gap) : e.gap
        after = e.sentence_after.to_s
        words = after.scan(/\p{L}+/)
        bad = if e.trigger_text_de.to_s.start_with?("Bei ") # reflexive pronoun rows ("Bei „sich beeilen“ ...") name the right verb
          false
        elsif e.trigger_key.start_with?("prep:")
          ex.zu_infinitive?(after)
        else
          (e.trigger_key == "verb:haben" && ex.auxiliary_haben?(words)) || ex.time_adverbial?(gap) || ex.clause_particle?(after) ||
            (e.trigger_key == "verb:mögen" && ex.modal_moegen?(after)) || ex.zu_infinitive?(after) || (e.trigger_key == "verb:lesen" && e.sentence_before.to_s.strip.match?(/\blasst\z/i))
        end
        retire!(e, now: now) && (retired += 1) if bad
      end
      retired
    end

    # Stored rows (any source but the hand-written seeds) that negate an adjective-carrying noun without a context cue ("kein witziger Spieleabend").
    def retire_negated_adjectives!(now: Time.current)
      retired = 0
      ::Exercise.where(status: PoolView::LIVE).where.not(source: "seed").find_each do |e|
        next unless e.gap.is_a?(Hash) && e.gap.dig("det", "type") == "neg" && Array(e.gap["adj"]).any?
        next unless TailAudit.negated_adjective_problem([ e.sentence_before, "___", e.sentence_after ].join(" "), e.gap)

        retire!(e, now: now) && (retired += 1)
      end
      retired
    end

    # Stored generated rows whose adjective no longer passes the plausibility rules ("unter kaltem Lärm"): retired, so a rule fix cleans the pool by itself.
    def retire_implausible_adjectives!(registry: Grammar::Registry.current, now: Time.current)
      rules = Plausibility.new(lexicon: registry.lexicon, tails: registry.tails, plural_cue: registry.plural_cue)
      retired = 0
      ::Exercise.where(status: PoolView::LIVE, source: "mock").find_each do |e|
        next unless e.gap.is_a?(Hash) && e.gap["type"] == "np"

        frame = e.frame_id && registry.frames.find(e.frame_id)
        text = [ e.sentence_before, "___", e.sentence_after ].join(" ")
        # the adjective must suit the noun, and so must the tail clause (", der sehr nützlich ist" after "Stress": data/grammar/noun_fit.yaml)
        next unless (Array(e.gap["adj"]).any? && rules.adjective_problem(e.gap)) || rules.tail_problem(e.gap, text, frame) ||
                    (frame && rules.determiner_problem(e.gap, frame))

        retire!(e, now: now) && (retired += 1)
      end
      retired
    end

    # "Das Teammitglied ist neu. Der Chef informiert es" / "Das Kind ist draußen. … überraschen wir es": people are not referred to with "es" (user report rep_EHE22B1RWQJBXRB6).
    # A genitive attribute is explained with the noun it belongs to in this very sentence ("Wessen Menge?"), not with the frame's general line.
    def trigger_text(candidate)
      text = candidate.trigger["id"].to_s == "genitivattribut" ? Corpus::Importer.genitive_text(candidate.sentence_before) : nil
      (text || candidate.trigger["text_de"].to_s).presence
    end

    # The sentence has a tail clause that is no longer part of its frame's template.
    def dropped_tail?(frame, text, registry)
      return false if frame.slots.key?("tail")

      clause = registry.tails.find_in(text) or return false
      clause.phrases.none? { |ph| frame.text.include?(ph) }
    end

    def negated_praise?(exercise)
      gap = exercise.gap
      text = [ exercise.sentence_before, "___", exercise.sentence_after ].join(" ")
      gap.is_a?(Hash) && TailAudit.negation_problem(text, gap).present?
    end

    def retire_duplicate_texts!(now: Time.current)
      live = ::Exercise.where(status: PoolView::LIVE).where.not(text_digest: nil)
      dup_digests = live.group(:text_digest, :primary_rule_context_id).having("COUNT(*) > 1").pluck(:text_digest).uniq
      retired = 0
      dup_digests.each_slice(500) do |slice|
        live.where(text_digest: slice).order(:id).to_a.group_by { |e| [ e.text_digest, e.primary_rule_context_id ] }.each_value do |rows|
          next if rows.size < 2

          keep = rows.min_by { |e| [ e.source_seed? ? 0 : 1, e.id ] }
          (rows - [ keep ]).each { |e| retire!(e, now: now) && (retired += 1) }
        end
      end
      retired
    end

    def stats
      by_status = ::Exercise.group(:status).count
      by_source = ::Exercise.where(status: "active").group(:source).count
      per_rc = ::Exercise.status_active.group(:primary_rule_context_id).count
      { by_status: by_status, active_by_source: by_source, rcs_with_active: per_rc.size, min_per_rc: per_rc.values.min, total_active: by_status.fetch("active", 0) }
    end
  end
end
