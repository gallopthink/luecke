module Content
  # The word popovers: a short translation of a German word in the learner's language (data/translations/<code>.yaml: lemma => gloss).
  # A word in a sentence is found by its own spelling, by the lemma the known forms give it (kleinen -> klein, Kollegen -> Kollege) and,
  # last, by a plain ending strip. Words without an entry (and the basic function words) get no popover.
  module Glossary
    LANGUAGES = { "en" => "English", "fr" => "Français" }.freeze
    ENDINGS = %w[n en e er es s st t te ten et].freeze
    TOKEN = /[[:alpha:]ÄÖÜäöüß-]+/

    module_function

    def entries(lang)
      return {} unless LANGUAGES.key?(lang)

      (@entries ||= {})[lang] ||= begin
        file = (defined?(Rails) ? Rails.root : Pathname.new(File.expand_path("../../..", __dir__))).join("data", "translations", "#{lang}.yaml")
        (File.file?(file) ? YAML.safe_load_file(file) : {}).to_h.transform_keys(&:to_s).freeze
      end
    end

    # Translation of one word, or nil.
    def lookup(word, lang)
      dict = entries(lang)
      return nil if dict.empty?

      w = word.to_s
      return dict[w] || dict[w.downcase] || dict[w.capitalize] if dict.key?(w) || dict.key?(w.downcase) || dict.key?(w.capitalize)

      lemma = lemmas(w).find { |l| dict.key?(l) }
      return dict[lemma] if lemma

      return nil unless w.match?(/\A[[:upper:]]/) # a plain ending strip only for nouns: it turns "wegen" into "Weg"

      stem = ENDINGS.sort_by { |e| -e.size }.filter_map { |e| w.delete_suffix(e) if w.end_with?(e) && w.size - e.size >= 3 }.find { |s| dict.key?(s) || dict.key?(s.capitalize) }
      stem && (dict[stem] || dict[stem.capitalize])
    end

    def lemmas(word)
      Grammar::Registry.current.inflector.analyze(word).map(&:lemma).uniq
    rescue StandardError
      []
    end
  end
end
