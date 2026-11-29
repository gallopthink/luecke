module Grammar
  # AC-30: A1 notes and rule-card variants may use only a1_allowed_words.txt + grammar_glossary.txt and no sentence over 15 words.
  class A1Words
    MAX_WORDS = 15

    def self.load(dir: nil)
      words = %w[a1_allowed_words.txt grammar_glossary.txt].flat_map { |f| Data.lines(f, dir: dir) }.map { |l| l.split("#").first.to_s.strip.downcase }.reject(&:empty?)
      new(words)
    end

    def initialize(words)
      @allowed = words.to_set.freeze
    end

    def allowed?(word) = @allowed.include?(word.to_s.downcase)

    def size = @allowed.size

    def tokens(text)
      t = text.gsub(/\{\w+\}/, " ").delete("*").gsub(/(?<![\p{L}\d])-[a-zäöüß]+/, " ")
      t.scan(/[A-Za-zÄÖÜäöüß][A-Za-zÄÖÜäöüß0-9-]*/)
    end

    def sentences(text)
      text.gsub(/\{\w+\}/, "X").delete("*").strip.split(/(?<=[.!?])\s+/).reject(&:empty?)
    end

    # Words in quotes („...“) are the learner's or the expected forms and are not vocabulary; they are skipped.
    def violations(text, check_length: true, skip_quoted: true)
      body = skip_quoted ? text.gsub(/„[^“]*“/, " ") : text
      body = body.gsub(/Fehler:(.*?)Richtig:/m, " Fehler: ")
      unknown = tokens(body).reject { |t| allowed?(t) }.map(&:downcase).uniq
      long = check_length ? sentences(text).select { |s| tokens(s).size > MAX_WORDS } : []
      { unknown_words: unknown, too_long: long }
    end

    def clean?(text, **opts)
      v = violations(text, **opts)
      v[:unknown_words].empty? && v[:too_long].empty?
    end
  end
end
