module Learning
  # The nouns of the gender drill: every noun of the lexicon with its gender (der / die / das), plus a memory hook where the ending decides.
  module GenderWords
    ARTICLE = { "m" => "der", "f" => "die", "n" => "das" }.freeze
    # Endings that decide the gender (reliable enough to teach); a hook is only shown when the ending agrees with the word's real gender.
    ENDINGS = {
      "f" => %w[ung heit keit schaft ion tät ik ur],
      "n" => %w[chen lein ment um ma],
      "m" => %w[ling ismus ist ant or]
    }.freeze

    Word = Data.define(:lemma, :gender, :cefr) do
      def article = ARTICLE.fetch(gender)

      # [gender, ending] when an ending decides this word's gender, else nil.
      def hint
        suffix = ENDINGS.fetch(gender).find { |s| lemma.downcase.end_with?(s) }
        suffix && [ gender, suffix ]
      end

      def to_card = { "format" => "gender", "lemma" => lemma, "article" => article, "gender" => gender, "cefr" => cefr, "hint" => hint }
    end

    module_function

    def all(raw = nil)
      return build(raw) if raw

      @all ||= begin
        lex = build(Grammar::Data.load("lexicon"))
        known = lex.map(&:lemma).to_set
        (lex + build(Grammar::Data.load("extra_gender_nouns")).reject { |w| known.include?(w.lemma) }).freeze
      end
    end

    # Drill-only nouns (data/grammar/extra_gender_nouns.yaml): they never appear in a sentence, so they join a drill through a miss only.
    def extra_lemmas = (@extra_lemmas ||= Array(Grammar::Data.load("extra_gender_nouns")["nouns"]).map { |n| n["lemma"] }.to_set)

    def build(raw)
      Array(raw["nouns"]).filter_map do |n|
        next unless ARTICLE.key?(n["gender"])

        Word.new(lemma: n.fetch("lemma"), gender: n["gender"], cefr: n["cefr"].to_s)
      end.freeze
    end

    def find(lemma) = all.find { |w| w.lemma == lemma }
  end
end
