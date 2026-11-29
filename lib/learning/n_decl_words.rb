module Learning
  # The word bank of the n-Deklination drill (data/grammar/ndecl_words.yaml): masculine nouns with and without n-Deklination, each with the
  # four singular forms shown on the card.
  module NDeclWords
    Word = Data.define(:lemma, :n_decl, :forms) do
      def nominative = forms.fetch("nom")

      # What helps to remember the word: a [kind, suffix] pair the view turns into a German sentence.
      #   n-Deklination: "e" (-e, a person or an animal), "suffix" (-ent, -ant, -ist, -at, -graf, -soph, -ik), "exception" (learn it)
      #   no n-Deklination: "er" (-er, -el, -or: the usual jobs and family words), "plain"
      def cue
        if n_decl
          return [ "e", nil ] if lemma.end_with?("e")

          suffix = %w[ent ant ist at graf soph ik].find { |s| lemma.end_with?(s) }
          suffix ? [ "suffix", suffix ] : [ "exception", nil ]
        else
          lemma.match?(/(er|el|or)\z/) ? [ "er", nil ] : [ "plain", nil ]
        end
      end

      # JSON-safe hash stored in a drill card.
      def to_card = { "lemma" => lemma, "n_decl" => n_decl, "forms" => forms, "cue" => cue }
    end

    module_function

    # The bank, memoised; pass `raw` (a parsed yaml Hash) to build a separate one (tests).
    def all(raw = nil)
      return build(raw) if raw

      @all ||= build(Grammar::Data.load("ndecl_words"))
    end

    def build(raw)
      (Array(raw["n_decl"]).map { |h| n_decl_word(h) } + Array(raw["contrast"]).map { |h| contrast_word(h) }).freeze
    end

    def n_decl_word(h)
      lemma = h.fetch("lemma")
      obl = h.fetch("obl")
      Word.new(lemma: lemma, n_decl: true, forms: { "nom" => "der #{lemma}", "akk" => "den #{obl}", "dat" => "dem #{obl}", "gen" => "des #{h['gen'] || obl}" })
    end

    def contrast_word(h)
      lemma = h.fetch("lemma")
      Word.new(lemma: lemma, n_decl: false, forms: { "nom" => "der #{lemma}", "akk" => "den #{lemma}", "dat" => "dem #{lemma}", "gen" => "des #{h.fetch('gen')}" })
    end

    def find(lemma) = all.find { |w| w.lemma == lemma }
  end
end
