module Learning
  # What the answer checker + diagnosis tell the engine (the adapter contract between the content engine and Learning).
  #
  #   verdict          "correct" | "correct_typo" | "correct_transliterated" | "incorrect"
  #   correct          true for the first three
  #   normalized       normalized typed answer
  #   matched_variant  the expected answer that matched (or the canonical one when incorrect)
  #   outcomes         Array<Attribution::Outcome>, one per rule-context tagged on the exercise
  #   diagnosis        free-form Hash (token diff, error patterns) stored on the attempt and passed to the feedback builder
  #   hint, spelling_note   optional, passed through to the feedback
  #   record           false for input that must not count as an attempt (whole sentence typed, AC "format" hint)
  Grading = Data.define(:verdict, :correct, :normalized, :matched_variant, :outcomes, :diagnosis, :hint, :spelling_note, :record) do
    def self.build(verdict:, outcomes:, normalized: nil, matched_variant: nil, diagnosis: {}, hint: nil, spelling_note: nil, record: true)
      new(verdict: verdict.to_s, correct: %w[correct correct_typo correct_transliterated].include?(verdict.to_s), normalized: normalized,
          matched_variant: matched_variant, outcomes: outcomes, diagnosis: diagnosis, hint: hint, spelling_note: spelling_note, record: record)
    end
  end
end
