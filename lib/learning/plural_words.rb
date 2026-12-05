module Learning
  # The nouns of the plural cards: every noun of the lexicon with its plural ("der Gast" -> "die Gäste") and three wrong plurals built with the
  # other German plural patterns (Gaste, Gasten, Gäster ...), so the card asks for the pattern, not for spelling.
  module PluralWords
    ARTICLE = { "m" => "der", "f" => "die", "n" => "das" }.freeze
    UMLAUT = { "au" => "äu", "a" => "ä", "o" => "ö", "u" => "ü" }.freeze

    Word = Data.define(:lemma, :gender, :plural, :cefr) do
      def article = ARTICLE.fetch(gender)

      # The card; `seed` fixes which wrong plurals are offered and their order (the same word looks the same in one drill).
      def to_card(seed: 0)
        rng = Random.new(Zlib.crc32("#{lemma}:#{seed}"))
        options = ([ plural ] + PluralWords.distractors(lemma, plural).shuffle(random: rng).first(3)).shuffle(random: rng)
        { "format" => "plural", "lemma" => lemma, "article" => article, "plural" => plural, "options" => options, "cefr" => cefr }
      end
    end

    module_function

    def all(raw = nil)
      return build(raw) if raw

      @all ||= build(Grammar::Data.load("lexicon"))
    end

    # Only nouns with a real plural (no "pl_only" / uncountable entries) and enough different wrong forms to choose from.
    def build(raw)
      Array(raw["nouns"]).filter_map do |n|
        pl = n["plural"].to_s
        next if pl.empty? || !ARTICLE.key?(n["gender"]) || distractors(n.fetch("lemma"), pl).size < 3

        Word.new(lemma: n.fetch("lemma"), gender: n["gender"], plural: pl, cefr: n["cefr"].to_s)
      end.freeze
    end

    def find(lemma) = all.find { |w| w.lemma == lemma }

    # The word with an umlaut on its only vowel (Gast -> Gäst, Haus -> Häus, Wort -> Wört), or nil: a word with several vowels or with
    # ei / ie / eu / e / i has no obvious place for one (no "Bestellüng", "Freünd").
    def umlauted(word)
      groups = word.downcase.to_enum(:scan, /[aeiouäöüy]+/).map { Regexp.last_match }
      return nil unless groups.size == 1

      m = groups.first
      key = m[0]
      return nil unless UMLAUT.key?(key)

      word[0...m.begin(0)] + UMLAUT.fetch(key) + word[m.end(0)..]
    end

    # Plurals the word could have by another pattern: -e, umlaut + -e, -(e)n, -er, umlaut + -er, -s, no ending, umlaut only, -nen.
    # The umlaut stem is taken from the real plural when it has one (Mutter -> Mütter), else from the word itself.
    def distractors(lemma, plural)
      u = plural.match?(/[äöü]/) && !lemma.match?(/[äöü]/) ? plural[0, lemma.length] : umlauted(lemma)
      stem_e = lemma.end_with?("e") ? lemma : "#{lemma}e"
      en = lemma.match?(/(e|el|er)\z/) ? "#{lemma}n" : "#{lemma}en"
      list = [ stem_e, en, "#{lemma}s", lemma ]
      list << (lemma.end_with?("e") ? "#{lemma}r" : "#{lemma}er") unless lemma.end_with?("er") # Reise -> Reiser, never "Reiseer"
      list += [ "#{u}e", u ] if u
      list << "#{u}er" if u && !u.end_with?("er")
      list << "#{lemma}nen" if lemma.end_with?("in")
      list.compact.uniq.reject { |f| f.casecmp?(plural) }
    end
  end
end
