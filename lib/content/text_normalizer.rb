require "unicode_normalize/normalize"

module Content
  # Text handling for the answer checker (docs/02-architecture.md 6.1). Pure.
  module TextNormalizer
    PUNCT_CHARS = ".,;:!?„“”\"'()‚‘’«»".freeze
    PUNCT_EDGE = /\A[#{Regexp.escape(PUNCT_CHARS)}]+|[#{Regexp.escape(PUNCT_CHARS)}]+\z/
    UMLAUT_MAP = { "ä" => "ae", "ö" => "oe", "ü" => "ue", "ß" => "ss" }.freeze

    module_function

    def nfc(str) = str.to_s.unicode_normalize(:nfc)

    # Collapse any whitespace (including NBSP and tabs) to single spaces and trim.
    def squish(str) = nfc(str).gsub(/[[:space:]]+/, " ").strip

    def strip_punctuation(str)
      s = str.to_s.strip
      prev = nil
      until s == prev
        prev = s
        s = s.gsub(PUNCT_EDGE, "").strip
      end
      s
    end

    # NFC, trim, collapse spaces, strip enclosing punctuation of the whole string.
    def normalize(str) = strip_punctuation(squish(str))

    def tokens(str) = normalize(str).split(" ").map { |t| strip_punctuation(t) }.reject(&:empty?)

    def blank?(str) = tokens(str).empty?

    # downcase, then ä->ae, ö->oe, ü->ue, ß->ss
    def fold(str) = nfc(str).downcase.gsub(/[äöüß]/, UMLAUT_MAP)

    # [folded, marks]: marks[i] is true when folded[i] was produced by an umlaut/ß expansion.
    def fold_marks(str)
      folded = +""
      marks = []
      nfc(str).downcase.each_char do |ch|
        if (rep = UMLAUT_MAP[ch])
          folded << rep
          rep.length.times { marks << true }
        else
          folded << ch
          marks << false
        end
      end
      [ folded, marks ]
    end

    # Canonical text for exact-duplicate detection: folded, punctuation spacing removed.
    def digest_text(*parts)
      fold(parts.join(" ")).gsub(/[[:space:]]+/, " ").gsub(/\s+([.,!?;:])/, '\1').strip
    end

    def words(str) = fold(str).scan(/[[:alpha:]]+(?:-[[:alpha:]]+)*/)
  end
end
