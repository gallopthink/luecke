module Content
  # Which answer tokens were wrong and why (docs/02-architecture.md 6.1 outputs, 6.8 step 1). Pure.
  #
  #   d = Content::Diagnosis.call(verdict, exercise.token_info, inflector)
  #   d[:slot_outcomes]  # [{slot: 0, correct: true, weight: 1.0}, ...]  one per answer token
  #   d[:errors]         # [{slot:, given:, expected:, given_facets:, expected_facets:, kind:, expected_lemma:, role:}, ...]
  #   d[:attributable]   # false for word-count / order errors (every RC gets weight 0.5)
  module Diagnosis
    UNATTRIBUTABLE_WEIGHT = 0.5

    module_function

    # kind: :case, :gn, :case_and_gn, :ending, :wrong_word, :unknown_form, :plural_form, :same_form
    def call(verdict, token_info, inflector)
      info = Array(token_info).map { |i| i.to_h.transform_keys(&:to_s) }
      diff = verdict.token_diff || []
      attributable = !%i[count order].include?(verdict.diff_kind) && !verdict.format_error?
      outcomes = []
      errors = []
      diff.each_with_index do |d, i|
        correct = d[:ok]
        outcomes << { slot: i, correct: correct, weight: attributable || correct ? 1.0 : UNATTRIBUTABLE_WEIGHT }
        next if correct || d[:expected].nil? || d[:status].to_s == "misplaced" # a right word in the wrong place: an order error, no form to explain

        errors << error_for(i, d, info[i] || {}, inflector) if attributable
      end
      if verdict.correct?
        outcomes = (info.size.nonzero? || diff.size).times.map { |i| { slot: i, correct: true, weight: 1.0 } }
        errors = []
      end
      { slot_outcomes: outcomes, errors: errors, attributable: attributable }
    end

    # Per rule-context outcome from slot outcomes. slots_by_rc: { "ART.DAT.M.DEF" => [0], ... } (exercise_rule_contexts.slots).
    # An RC is correct when all its slots are correct; unattributable errors give every RC correct=false, weight 0.5.
    def rc_outcomes(diagnosis, slots_by_rc)
      slots_by_rc.map do |rc, slots|
        mine = diagnosis[:slot_outcomes].select { |o| slots.include?(o[:slot]) }
        if !diagnosis[:attributable] && diagnosis[:slot_outcomes].any? { |o| !o[:correct] }
          { rc_code: rc, correct: false, weight: UNATTRIBUTABLE_WEIGHT }
        else
          { rc_code: rc, correct: mine.all? { |o| o[:correct] }, weight: 1.0 }
        end
      end
    end

    def error_for(slot, d, info, inflector)
      expected_facets = info["facets"] || []
      hint = info["lemma"]
      analyses = inflector.analyze(d[:given], hint_lemma: hint)
      analyses = inflector.analyze(d[:given]) if analyses.empty?
      given_facets = analyses.flat_map(&:facets)
      {
        slot: slot, given: d[:given], expected: d[:expected], role: info["role"], expected_lemma: hint,
        expected_facets: expected_facets, given_facets: given_facets, given_analyses: analyses,
        kind: kind_of(d, analyses, expected_facets, hint)
      }
    end

    def kind_of(d, analyses, expected_facets, lemma)
      return :unknown_form if analyses.empty?

      same_lemma = analyses.select { |a| a.lemma == lemma }
      return :wrong_word if same_lemma.empty?
      return :same_form if Content::TextNormalizer.fold(d[:given]) == Content::TextNormalizer.fold(d[:expected])

      ef = expected_facets.first || {}
      gf = same_lemma.flat_map(&:facets)
      return (gf.any? { |g| g["verb_form"] == ef["verb_form"] } ? :ending : :verb_form) if ef["word_class"] == "verb"

      return :plural_form if ef["phenomenon"] && gf.none? { |g| g["phenomenon"] == ef["phenomenon"] }

      # The gender/number of the gap noun is known from the exercise, so a reading that keeps it is the likelier slip:
      # pick the reading with the fewest differing features, preferring "same gender/number, other case".
      best = gf.map do |g|
        [ ef["case"] && g["case"] != ef["case"], ef["gn"] && g["gn"] != ef["gn"] ].map { |x| x ? 1 : 0 }
      end.min_by { |case_d, gn_d| [ case_d + gn_d, gn_d ] }
      case best
      when [ 1, 1 ] then :case_and_gn
      when [ 1, 0 ] then :case
      when [ 0, 1 ] then :gn
      else :ending
      end
    end
  end
end
