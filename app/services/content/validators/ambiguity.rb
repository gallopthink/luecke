module Content
  module Validators
    # 7. Exactly one grammatical reading: one case, one determiner/case combination, one number (13.1).
    class Ambiguity
      NAME = "ambiguity".freeze

      def call(c, ctx)
        d = ctx.derived
        problem = case_problem(c, ctx, d)
        return Validators.fail!(NAME, "ambiguous_case", message: problem) if problem

        if c.gap["type"] == "np"
          noun = ctx.lexicon.noun(c.gap["noun"])
          gender = c.gap["number"] == "pl" ? "pl" : noun.gender
          declared = c.number_cue.is_a?(Hash) && c.number_cue["text"].to_s != "" ? c.number_cue : nil
          return Validators.fail!(NAME, "number_cue_missing") unless c.number_cue.is_a?(Hash) && c.number_cue["kind"].to_s != ""
          return Validators.fail!(NAME, "number_cue_wrong_number", declared: c.number_cue["forces"]) if c.number_cue["forces"] && c.number_cue["forces"] != c.gap["number"]

          if c.number_cue["kind"] == "label" # real-world sentence: the number is shown to the learner as a label, so it only must not be contradicted
            return Validators.fail!(NAME, "number_label_not_allowed") unless ctx.source == :corpus

            adm = NumberCue.default.admits(c.sentence_with_gap, case: c.gap["case"], gender: gender)
            return Validators.fail!(NAME, "number_label_contradicted", admitted: adm.to_a.sort) unless adm.include?(c.gap["number"])

            return Validators.pass(NAME, number_label: c.gap["number"])
          end
          res = NumberCue.default.check(c.sentence_with_gap, case: c.gap["case"], number: c.gap["number"], gender: gender, declared: declared)
          return Validators.fail!(NAME, "number_ambiguous", admitted: res.admitted.to_a.sort, errors: res.errors) unless res.ok?
        end
        Validators.pass(NAME)
      end

      private

      def case_problem(c, ctx, d)
        trig = c.trigger
        kase = c.gap["case"]
        if trig["kind"] == "prep"
          pr = ctx.lexicon.prep(trig["id"])
          if pr&.two_way && !d[:frame_locked]
            dir = trig["direction"] || ctx.registry.frames.find(c.frame_id.to_s)&.direction || direction_from_question(c)
            return "two-way preposition #{pr.id} needs a direction" unless dir
            return "direction #{dir} does not give #{kase}" unless { "wo" => "dat", "wohin" => "akk" }[dir] == kase
          end
        end
        governed = governed_cases(trig, ctx) - [ kase ]
        return nil if governed.empty? || c.gap["type"] != "np" && c.gap["type"] != "pron"

        outside = TextNormalizer.words("#{c.sentence_before} #{c.sentence_after}")
        governed.each do |other|
          next unless plausible?(c, ctx, other)

          alt = alternative(c, ctx, other) or next
          next if (alt & d[:answers]).any?
          next if occupied?(outside, other, ctx)

          return "#{trig['id']} also governs #{other} and the sentence does not fill that slot (alternative #{alt.first})"
        end
        nil
      end

      # "Wo hängt das Bild? Es hängt über ___" fixes the direction by its question word.
      def direction_from_question(c)
        words = TextNormalizer.words(c.sentence_before)
        return "wohin" if words.include?("wohin")

        "wo" if words.include?("wo")
      end

      def governed_cases(trig, ctx)
        case trig["kind"]
        when "verb" then ctx.lexicon.verb(trig["id"])&.governs&.map { |g| g["case"] } || []
        when "prep"
          pr = ctx.lexicon.prep(trig["id"])
          pr && !pr.two_way ? pr.governs : []
        else []
        end
      end

      PERSON_ROLES = %w[person recipient experiencer owner].freeze
      PERSON_SEM = %w[person role organisation animal].freeze

      # Would the gap word also make sense in the verb's other slot? A dative slot with a person role cannot take a document.
      def plausible?(c, ctx, other)
        return true unless c.trigger["kind"] == "verb" && c.gap["type"] == "np"

        entry = ctx.lexicon.verb(c.trigger["id"])&.governs&.find { |g| g["case"] == other }
        return true unless entry && PERSON_ROLES.include?(entry["role"])

        (ctx.lexicon.noun(c.gap["noun"])&.sem.to_a & PERSON_SEM).any?
      end

      def alternative(c, ctx, other)
        ctx.inflector.inflect(c.gap.merge("case" => other), trap: false).variants
      rescue Grammar::InflectionError, Grammar::GapSpec::Invalid
        nil
      end

      def noun_in_case?(lemma, word, kase, ctx)
        noun = ctx.lexicon.noun(lemma) or return false
        %w[sg pl].any? do |num|
          next false if num == "pl" && !noun.plural_form?

          ctx.inflector.noun_forms(noun, kase, num).first.any? { |f| TextNormalizer.fold(f) == word }
        end
      rescue Grammar::InflectionError
        false
      end

      # Is the other slot filled elsewhere in the sentence? A determiner/pronoun reading with that case counts, and so does a bare
      # noun (no determiner before it) whose form is that case. Ambiguous readings (die = nom/akk) still count: the check is a filter
      # against sentences that visibly leave the slot open, not a parser.
      def occupied?(words, kase, ctx)
        words.each_with_index.any? do |w, i|
          analyses = ctx.inflector.analyze(w)
          analyses.any? { |an| an.facets.any? { |f| f["case"] == kase } } ||
            (bare?(words, i, ctx) && analyses.any? { |an| an.role == :noun && noun_in_case?(an.lemma, w, kase, ctx) })
        end
      end

      def bare?(words, index, ctx)
        return true if index.zero?

        ctx.inflector.analyze(words[index - 1]).none? { |an| %i[det adj pron].include?(an.role) }
      end
    end
  end
end
