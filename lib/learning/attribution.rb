module Learning
  # Turns a verdict plus per-slot outcomes into per-rule-context outcomes (docs/02-architecture.md 6.1, last paragraph):
  # an RC is correct if all its slots are correct; a wrong token is blamed only on the RCs covering that slot; word-count
  # or order errors cannot be attributed, so every RC gets correct = false with weight 0.5; a forgiven typo and a
  # transliteration count as correct everywhere.
  module Attribution
    Outcome = Data.define(:rc_code, :correct, :weight)
    CORRECT = %w[correct correct_typo correct_transliterated].freeze

    module_function

    # rc_slots: {rc_code => [slot indexes]}; slot_outcomes: [{slot:, correct:}] (as returned by Content::Diagnosis).
    def outcomes(verdict:, rc_slots:, slot_outcomes: [], unattributable: false)
      verdict = verdict.to_s
      return rc_slots.keys.map { |c| Outcome.new(c, true, 1.0) } if CORRECT.include?(verdict)
      return rc_slots.keys.map { |c| Outcome.new(c, false, 0.5) } if unattributable || slot_outcomes.empty?

      wrong_slots = slot_outcomes.reject { |s| s[:correct] }.map { |s| s[:slot] }
      rc_slots.map do |code, slots|
        covered = Array(slots)
        # An RC without slot information is blamed when anything is wrong (it cannot be cleared).
        hit = covered.empty? ? wrong_slots.any? : (covered & wrong_slots).any?
        Outcome.new(code, !hit, 1.0)
      end
    end
  end
end
