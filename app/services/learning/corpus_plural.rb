module Learning
  # Plural cards for every noun the learner met, not only the nouns of the lexicon: a noun from an imported sentence ("Wahl", "Kölner")
  # gets its plural from the sentence itself (owner, 2026-12-03: "demokratischen Wählen" must become a card).
  #   CorpusPlural.find("Wahl") -> PluralWords::Word(lemma: "Wahl", gender: "f", plural: "Wahlen") or nil
  module CorpusPlural
    CACHE = Concurrent::Map.new
    NO_DAT_N = %w[n en s].freeze # plural classes whose Dativ Plural adds nothing

    module_function

    def find(lemma)
      PluralWords.find(lemma) || CACHE.compute_if_absent(lemma.to_s) { from_exercises(lemma.to_s) || false } || nil
    end

    def from_exercises(lemma)
      gender = GenderWords.find(lemma)&.gender or return nil
      Exercise.where(head_lemma: lemma).where("CAST(token_info AS TEXT) LIKE ?", "%plural_formation%").limit(30).pluck(:token_info).each do |info|
        Array(info).each do |t|
          next unless t["role"] == "noun" && t["lemma"] == lemma

          facets = Array(t["facets"])
          pl = facets.find { |f| f["phenomenon"] == "plural_formation" } or next
          form = t["form"].to_s
          form = form.chop if facets.any? { |f| f["phenomenon"] == "dat_pl_n" } && !NO_DAT_N.include?(pl["plural_class"]) && form.end_with?("n")
          next if form.empty? || (PluralWords.square(lemma, form).nil? && PluralWords.distractors(lemma, form).size < PluralWords::MIN_DISTRACTORS)

          return PluralWords::Word.new(lemma: lemma, gender: gender, plural: form, cefr: "B1")
        end
      end
      nil
    end
  end
end
