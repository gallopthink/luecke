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
        # umlaut or not x the right ending or its closest rival, so neither the umlaut nor the ending gives the answer away ("Mäntel"
        # as the only umlaut among four could be guessed; owner, 2026-12-13); the old random pick where no such square exists
        options = PluralWords.square(lemma, plural) ||
                  ([ plural ] + PluralWords.distractors(lemma, plural).shuffle(random: rng).first(3))
        options = options.shuffle(random: rng)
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
        next if pl.empty? || !ARTICLE.key?(n["gender"])
        next if square(n.fetch("lemma"), pl).nil? && distractors(n.fetch("lemma"), pl).size < MIN_DISTRACTORS

        Word.new(lemma: n.fetch("lemma"), gender: n["gender"], plural: pl, cefr: n["cefr"].to_s)
      end.freeze
    end

    # two believable wrong plurals are better than three where one is ruled out at a glance (Lehrere)
    MIN_DISTRACTORS = 2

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

    # [right, 3 rivals] as a 2 x 2 square: stem with and without umlaut x the right ending and the most plausible other one
    # (Mantel: Mäntel / Mantel / Mänteln / Manteln). nil when the word has no umlaut stem or the plural is irregular (Museum -> Museen).
    def square(lemma, plural)
      u = plural.match?(/[äöü]/) && !lemma.match?(/[äöü]/) ? plural[0, lemma.length] : umlauted(lemma)
      return nil unless u && u != lemma

      stem = plural.start_with?(u) ? u : (plural.start_with?(lemma) ? lemma : nil) or return nil
      ending = plural.delete_prefix(stem)
      rivals = if lemma.match?(/(en|chen|lein)\z/) then [ "", "s" ]
               elsif lemma.match?(/(el|er)\z/) then [ "", "n", "s" ]
               elsif lemma.end_with?("e") then [ "n", "", "s" ]
               else [ "e", "er", "en", "", "s" ]
               end
      rival = (rivals - [ ending ]).first
      forms = [ "#{stem}#{ending}", "#{stem == u ? lemma : u}#{ending}", "#{stem}#{rival}", "#{stem == u ? lemma : u}#{rival}" ]
      forms.uniq.size == 4 ? forms : nil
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
      # forms no German plural has, which a learner rules out at a glance: Onkeler, Lehrere, Gartene, Autoen
      list.reject! { |f| f.match?(/(el|er|en)(e|er|en)\z/i) } if lemma.match?(/(el|er|en)\z/)
      list.reject! { |f| f.match?(/[aiou](e|en|er)\z/i) } if lemma.match?(/[aiou]\z/)
      list.compact.uniq.reject { |f| f.casecmp?(plural) }
    end
  end
end
