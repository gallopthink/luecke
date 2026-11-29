module Grammar
  # Regional words in standard Hochdeutsch spelling (data/grammar/regional.yaml): "Kiez", "Späti", "Schrippe", "Kölsch". They flavour informal
  # frames, seeds and generated sentences; dialect SPELLING ("det", "ick", "jut") is never allowed (see DIALECT_SPELLINGS and validate_all.py).
  class Regional
    Entry = Struct.new(:word, :region, :meaning_de, :register, keyword_init: true)

    # Spellings that only exist in dialect writing; a sentence containing one of them is rejected.
    DIALECT_SPELLINGS = %w[ick dit det wat jeht jibt jut juut nüscht isch hamse kannste haste biste isses wollta weeß].freeze

    attr_reader :entries

    def self.load(dir: nil) = new(Data.load("regional", dir: dir))

    def initialize(raw)
      errors = []
      Data.check_keys(raw, where: "regional.yaml", required: %w[version entries], errors: errors)
      @entries = Array(raw["entries"]).map do |h|
        Data.check_keys(h, where: "regional.yaml", required: %w[word region meaning_de register], errors: errors)
        Entry.new(word: h["word"], region: h["region"], meaning_de: h["meaning_de"], register: h["register"])
      end.freeze
      raise DataError, errors unless errors.empty?
    end

    def words = entries.map(&:word)

    # The dialect spelling found in a text, or nil.
    def self.dialect_spelling(text)
      text.to_s.scan(/[[:alpha:]]+/).find { |w| DIALECT_SPELLINGS.include?(w.downcase) }
    end

    # "Kiez (Berlin: Stadtviertel, in dem man sich kennt)"
    def prompt_list(limit: 40)
      entries.first(limit).map { |e| "#{e.word} (#{e.region}: #{e.meaning_de})" }.join("; ")
    end
  end
end
