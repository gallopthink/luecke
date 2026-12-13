module Content
  module Generators
    # Offline, deterministic generator: frames x lexicon, seeded by spec.seed. Zero network, zero cost.
    # The Inflector decides which gap shapes serve the target rule-context; frame slots supply the surrounding sentence.
    class Mock < Base
      Skipped = Struct.new(:reason, :detail)

      def initialize(registry: Grammar::Registry.current)
        @registry = registry
        @shape_cache = {}
        @number_cue = NumberCue.new(registry)
        @rules = Plausibility.new(lexicon: registry.lexicon, tails: registry.tails, plural_cue: registry.plural_cue)
      end

      def provider = :mock

      def generate(spec)
        rng = Random.new(spec.seed)
        frames = eligible_frames(spec)
        result = GenerationResult.new(provider: :mock, model: "mock-v1", raw_ref: "mock:#{spec.digest[0, 12]}")
        return result.tap { |r| r.notes << "no frame for #{spec.primary_rc}" } if frames.empty?

        order = frames.shuffle(random: rng)
        used_nouns = []
        @pool_nouns = pool_noun_counts(spec.primary_rc)
        last_frame = nil
        tries = 0
        while result.candidates.size < spec.count && tries < spec.count * 12
          tries += 1
          pool = order.reject { |f| f.id == last_frame }
          pool = order if pool.empty?
          frame = pool[tries % pool.size]
          cand = build(frame, spec, rng, used_nouns) or next
          result.candidates << cand
          last_frame = frame.id
          used_nouns << cand.gap["noun"] if cand.gap["noun"]
        end
        result
      end

      private

      # head lemma => live pool rows of this rule-context; {} without a database (pure use)
      def pool_noun_counts(rc_code)
        return {} unless defined?(::Exercise) && rc_code

        ::Exercise.joins("INNER JOIN rule_contexts ON rule_contexts.id = exercises.primary_rule_context_id")
                  .where(status: PoolView::LIVE, rule_contexts: { code: rc_code }).where.not(head_lemma: nil).group(:head_lemma).count
      rescue StandardError
        {}
      end

      def eligible_frames(spec)
        lvl = Grammar::Data::CEFR.index(spec.cefr)
        frames = if spec.frame_id
          [ @registry.frames.find(spec.frame_id) ].compact
        else
          @registry.frames.for_rc(spec.primary_rc)
        end
        banned = spec.lexical["banned_frame_ids"]
        frames.select do |f|
          !banned.include?(f.id) &&
            Grammar::Data::CEFR.index(f.cefr) <= lvl + 1 &&
            (spec.domain.nil? || f.domains.include?(spec.domain)) &&
            (spec.register.nil? || f.register == spec.register)
        end
      end

      # [[gap, codes]] for a frame, computed once per generator instance. The rule-contexts of a shape depend only on the noun's
      # inflection class, the determiner and the adjective count, so the Inflector runs once per such group.
      def shapes(frame)
        @shape_cache[frame.id] ||= begin
          memo = {}
          Grammar::GapEnumerator.shapes(frame, @registry).filter_map do |g|
            key = g["type"] == "np" ? [ Grammar::GapEnumerator.signature(@registry.lexicon.noun(g["noun"])), g["det"], g["adj"].size ] : g
            codes = memo.fetch(key) do
              memo[key] = begin
                @registry.inflector.rc_codes(g)[:codes]
              rescue Grammar::InflectionError, Grammar::DataError
                nil
              end
            end
            codes && [ g, codes ]
          end
        end
      end

      def build(frame, spec, rng, used_nouns)
        banned = spec.lexical["banned_lemmas"]
        allowed_ids = spec.lexical["noun_ids"]
        lvl = Grammar::Data::CEFR.index(spec.cefr)
        cands = shapes(frame).select do |g, codes|
          next false unless codes.include?(spec.primary_rc)
          next false if g["type"] == "np" && (banned.include?(g["noun"]) || (allowed_ids && !allowed_ids.include?(g["noun"])))

          next false if g["type"] == "np" && @rules.determiner_problem(g, frame)
          # "kein + Adjektiv" only where the sentence says why (TailAudit.negated_adjective_problem): the frame text has to carry the cue
          next false if g["type"] == "np" && g.dig("det", "type") == "neg" && Array(g["adj"]).any? && !frame.text.to_s.match?(TailAudit::NEGATION_CUE)
          next false if g["type"] == "np" && g["noun"] && Plausibility.noun_repeated?(g["noun"], frame.text.to_s.sub("___", " "))

          spec.gap_shape.nil? || spec.gap_shape.all? { |k, v| Array(v).map(&:to_s).include?(g[k.to_s].is_a?(Hash) ? g[k.to_s]["type"] : g[k.to_s].to_s) }
        end
        return nil if cands.empty?

        if (np = cands.select { |g, _| g["type"] == "np" }).any?
          single = np.select { |g, _| Array(g["adj"]).size <= 1 }
          np = single if single.any? # two adjectives only when the rule-context cannot be reached with one
          within = np.select { |g, _| noun_level(g["noun"]) <= lvl }
          cands = within.presence || np.select { |g, _| noun_level(g["noun"]) <= lvl + spec.lexical["gap_extra_levels"] }
          return nil if cands.empty?

          fresh = cands.reject { |g, _| used_nouns.include?(g["noun"]) }
          cands = fresh if fresh.any?
          # nouns the pool of this rule-context has least are drawn first: a noun added to a frame later (the n-Deklination got
          # Architekt, Pilot, Zeuge ... next to the same eleven) reaches the learner instead of sitting behind the old ones
          if @pool_nouns.present?
            low = cands.map { |g, _| @pool_nouns.fetch(g["noun"], 0) }.min
            cands = cands.select { |g, _| @pool_nouns.fetch(g["noun"], 0) == low }
          end
        end
        gap = cands[rng.rand(cands.size)].first.dup
        if gap["type"] == "np"
          gap["adj"] = pick_adjectives(gap, spec, rng, tone: frame.gap.to_h["adj_tone"]) or return nil
        end
        compose(frame, gap, spec, rng)
      end

      def noun_level(id) = Grammar::Data::CEFR.index(@registry.lexicon.noun(id).cefr)

      # Adjectives that suit the noun (Plausibility); two only as a natural pair of different dimensions. nil when none fit.
      # tone: the frame's adj_tone. "negative" for a gap that names a trouble ("Wegen ___ musste das Fest ausfallen": not "schönen Wetters"),
      # "positive" for one that names something liked ("Im Urlaub genießen wir ___": not "schlechtes Wetter"). Owner, 2026-12-13: "makes no sense".
      def pick_adjectives(gap, spec, rng, tone: nil)
        n = Array(gap["adj"]).size
        return [] if n.zero?

        noun = @registry.lexicon.noun(gap["noun"])
        lvl = Grammar::Data::CEFR.index(spec.cefr)
        pool = @rules.adjectives_for(noun, level: lvl, banned: spec.lexical["banned_lemmas"])
        pool = pool.select { |a| Plausibility::NEGATIVE_TONE.include?(a.lemma) } if tone == "negative"
        pool = pool.reject { |a| Plausibility::UNPLEASANT.include?(a.lemma) } if tone == "positive"
        by_domain = spec.domain ? pool.select { |a| a.domains.include?(spec.domain) } : []
        pool = by_domain if by_domain.size >= 3
        return nil if pool.size < n

        first = pool[rng.rand(pool.size)]
        return [ first.lemma ] if n == 1

        return nil unless Plausibility::DIM_OF[first.lemma]

        second = pool.select do |a|
          dim = Plausibility::DIM_OF[a.lemma]
          a != first && dim && Plausibility::STACKABLE.include?([ Plausibility::DIM_OF[first.lemma], dim ].sort)
        end
        return nil if second.empty?

        [ first.lemma, second[rng.rand(second.size)].lemma ]
      end

      def compose(frame, gap, spec, rng)
        text = frame.text.dup
        frame.slots.each do |name, options|
          list = options.is_a?(Hash) ? Array(options[slot_key(gap)]) : Array(options)
          list = list.select { |o| @rules.tail_option_ok?(o, gap, frame) } if name == "tail"
          return nil if list.empty?

          text.gsub!("{#{name}}", list[rng.rand(list.size)])
        end
        return nil if text.include?("{")
        return nil if @rules.plural_problem(gap, text) # plural of an individuating noun without numeral/quantifier

        before, after = text.split("___", 2)
        domain = frame.domains.include?(spec.domain) ? spec.domain : frame.domains[rng.rand(frame.domains.size)]
        cand = Candidate.new(
          sentence_before: before.to_s.rstrip, sentence_after: after.to_s.lstrip, gap: gap, trigger: frame.trigger.slice("kind", "id", "text_de"),
          frame_id: frame.id, cefr: [ spec.cefr, frame.cefr ].max_by { |c| Grammar::Data::CEFR.index(c) }, domain: domain, register: frame.register,
          claimed_primary: spec.primary_rc, source_meta: { "provider" => "mock", "spec" => spec.digest }
        )
        inflected = @registry.inflector.inflect(gap)
        cand.claimed_answers = inflected.variants
        cand.lemmas = lemmas_for(cand, frame)
        cand.number_cue = number_cue(cand, frame, gap)
        cand
      rescue Grammar::InflectionError
        nil
      end

      def slot_key(gap)
        if gap["type"] == "np"
          gap["number"] == "pl" ? "pl" : @registry.lexicon.noun(gap["noun"]).gender
        else
          gap["person"] || gap["gn"]
        end
      end

      def number_cue(cand, frame, gap)
        return { "kind" => "fixed" } if gap["type"] == "pron"

        gender = gap["number"] == "pl" ? "pl" : @registry.lexicon.noun(gap["noun"]).gender
        found = @number_cue.analyze(cand.sentence_with_gap, case: gap["case"], gender: gender).cues.find { |c| c[2] == gap["number"] }
        { "kind" => frame.number_cue["kind"], "text" => found&.[](1), "forces" => gap["number"] }.compact
      end

      def lemmas_for(cand, frame)
        out = []
        out << cand.gap["noun"] if cand.gap["noun"]
        out.concat(Array(cand.gap["adj"]).uniq)
        out << frame.trigger["id"] if %w[verb prep].include?(frame.trigger["kind"])
        "#{cand.sentence_before} #{cand.sentence_after}".scan(/\p{Lu}[[:alpha:]-]+/).each do |tok|
          @registry.inflector.analyze(tok).each { |a| out << a.lemma if a.role == :noun }
        end
        out.uniq
      end
    end
  end
end
