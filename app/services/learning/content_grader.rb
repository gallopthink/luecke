module Learning
  # Adapter from the content engine (docs/02-architecture.md 4.1) to Learning::Grading. Anything that responds to
  # `grade(exercise:, typed:) -> Grading` can replace it (tests use a fake).
  #
  #   Content::AnswerChecker.new(inflector).check(typed:, variants:, token_info:) -> Verdict
  #       {result :correct/:correct_typo/:correct_transliterated/:incorrect, matched_variant, token_diff[], hint, normalized, spelling_note?}
  #   Content::Diagnosis.call(verdict, token_info, inflector) -> {slot_outcomes[{slot, correct, weight}], errors[]}
  class ContentGrader
    def initialize(inflector: nil, checker: nil, diagnosis: nil)
      @inflector = inflector
      @checker = checker
      @diagnosis = diagnosis
    end

    def grade(exercise:, typed:)
      checker = @checker || Content::AnswerChecker.new(inflector)
      verdict = checker.check(typed: typed, variants: exercise.answers, token_info: exercise.token_info)
      result = verdict.result.to_s
      diag = result == "incorrect" ? diagnose(verdict, exercise) : {}
      rc_slots = exercise.exercise_rule_contexts.includes(:rule_context).to_h { |e| [ e.rule_context.code, e.slots ] }
      outcomes = if exercise.gap.is_a?(Hash) && exercise.gap["type"] == "order"
        # word order: the clause is right or wrong as a whole, and a wrong order IS the mistake (full weight, not the 0.5 of an unclear error)
        ok = Attribution::CORRECT.include?(result)
        rc_slots.keys.map { |c| Attribution::Outcome.new(c, ok, 1.0) }
      else
        list = Attribution.outcomes(verdict: result, rc_slots: rc_slots, slot_outcomes: diag[:slot_outcomes] || [], unattributable: unattributable?(verdict))
        # which rule the mistake really hurts (Learning::CauseAttribution): "mit den Tage" is a Dativ -n, not a plural mistake
        if result == "incorrect" && !unattributable?(verdict)
          causes = (ErrorCause.call(token_info: exercise.token_info, raw_answer: typed, inflector: inflector)[:causes] rescue [])
          list = CauseAttribution.adjust(list, rc_slots, causes)
        end
        list
      end
      Grading.build(verdict: result, outcomes: outcomes, normalized: verdict.normalized, matched_variant: verdict.matched_variant,
                    diagnosis: { token_diff: verdict.token_diff, errors: diag[:errors] }, hint: verdict.hint,
                    spelling_note: verdict.respond_to?(:spelling_note) ? verdict.spelling_note : nil, record: !format_hint?(verdict.hint))
    end

    private

    def diagnose(verdict, exercise)
      (@diagnosis || Content::Diagnosis).call(verdict, exercise.token_info, inflector) || {}
    end

    # "Schreibe nur die Lücke." (whole sentence typed) is a UX guard, not an attempt.
    def format_hint?(hint) = hint.is_a?(Hash) && hint[:kind].to_s == "format"

    # Word-count / order errors cannot be blamed on a slot (docs/02-architecture.md 6.1).
    def unattributable?(verdict)
      Array(verdict.token_diff).any? { |d| %w[order missing extra].include?((d.respond_to?(:kind) ? d.kind : d[:kind]).to_s) }
    end

    def inflector = @inflector ||= Grammar::Registry.current.inflector
  end
end
