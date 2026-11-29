module Grammar
  # Plural naturalness (docs/data-formats.md section 13). A PLURAL gap with a low plural_affinity noun ("die Chefs", "die Sofas") is only natural when the
  # sentence outside the gap carries an explicit plural cue: a numeral (zwei) or quantifier (viele, mehrere, alle, beide ...) that quantifies the gap noun.
  # Verb agreement ("sie haben"), a pronoun or a tail clause never counts. Same algorithm as script/grammar/pluralcue.py; the shared fixture is
  # data/grammar/plural_cue_cases.yaml. Pure: no database.
  class PluralCue
    REASON = "plural_unnatural".freeze
    PREPOSITIONS = %w[für mit von bei an auf in zu aus nach über unter durch gegen ohne um vor neben zwischen].to_set.freeze

    attr_reader :cues

    def self.load(dir: nil) = new(Data.load("plural_cues", dir: dir))

    # Memoised per data directory (GRAMMAR_DATA_DIR may point elsewhere in tests).
    def self.default
      @defaults ||= {}
      @defaults[Data.dir] ||= load
    end

    def initialize(raw)
      errors = []
      Data.check_keys(raw, where: "plural_cues.yaml", required: %w[version numerals quantifiers], errors: errors)
      raise DataError, errors unless errors.empty?

      @cues = (Array(raw["numerals"]) + Array(raw["quantifiers"])).map(&:downcase).to_set.freeze
    end

    # The cue word that bears on the gap noun, or nil. sentence: the whole text with one ___.
    def explicit(sentence)
      seg = gap_clause(sentence) or return nil
      gap = seg.index("___")
      seg.each_with_index do |tok, i|
        next if i == gap || !@cues.include?(tok.downcase)
        # behind the gap only a floating quantifier right behind it or behind one verb ("Wir kennen ___ alle", "Die ___ sind alle da"), never "für alle"
        next if i > gap && !(i == gap + 1 || (i == gap + 2 && !PREPOSITIONS.include?(seg[gap + 1].downcase)))

        j = i + 1
        j += 1 while j < seg.size && seg[j] != "___" && !seg[j].match?(/\A\p{Lu}/) && !@cues.include?(seg[j].downcase)
        return tok.downcase if j >= seg.size || seg[j] == "___" || @cues.include?(seg[j].downcase)
      end
      nil
    end

    def explicit?(sentence) = !explicit(sentence).nil?

    # Reason string when a plural gap of a low-affinity noun has no explicit plural cue, else nil. Singular gaps and other nouns are always fine.
    def problem(gap, sentence, lexicon)
      return nil unless gap["type"] == "np" && gap["number"] == "pl" && gap["noun"]

      noun = lexicon.noun(gap["noun"])
      return nil unless noun&.low_plural_affinity?

      explicit?(sentence) ? nil : REASON
    end

    private

    def gap_clause(sentence)
      part = sentence.gsub("___", " ___ ").split(/(?<=[.!?])\s+/).find { |p| p.include?("___") } or return nil
      segs = [ [] ]
      part.gsub(/[„“”"'()–—:;?!.]/, " ").gsub(",", " , ").split.each { |t| t == "," ? segs << [] : segs.last << t }
      segs.find { |s| s.include?("___") }
    end
  end
end
