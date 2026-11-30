module Content
  # Does a right answer prove that the learner knew which case the trigger needs? Not when the same words are also right in another case:
  # "gegenüber der Kollegin" is Dativ, but "der Kollegin" is also the Genitiv, so a learner who believes "gegenüber" takes the Genitiv answers
  # it right too. Such an answer is no evidence for the trigger (owner decision 2026-11-30). Pure.
  module CaseEvidence
    # Cases a verb or preposition object could be mistaken for (the nominative is never governed by them).
    OTHER = { "akk" => %w[dat gen], "dat" => %w[akk gen], "gen" => %w[dat akk], "nom" => [] }.freeze

    module_function

    # gap: the exercise gap Hash; true when the right answer is also the answer in another case.
    def ambiguous?(gap, inflector)
      gap = gap.to_h.transform_keys(&:to_s)
      return false unless %w[np pron].include?(gap["type"])

      own = inflector.inflect(gap, trap: false).variants.map { |v| TextNormalizer.fold(v) }
      OTHER.fetch(gap["case"].to_s, []).any? do |c|
        other = inflector.inflect(gap.merge("case" => c), trap: false).variants.map { |v| TextNormalizer.fold(v) }
        (own & other).any?
      rescue Grammar::InflectionError
        false
      end
    rescue Grammar::InflectionError
      false
    end
  end
end
