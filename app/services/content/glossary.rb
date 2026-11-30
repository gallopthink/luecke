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

    # Translation of one word, or nil. Word class follows the spelling: a capitalised word is looked up as a noun first ("Bergen" -> Berg,
    # mountains, not "bergen", to rescue), a lower-case word never takes a noun entry ("morgen" is tomorrow, not "Morgen"; "junge" is young,
    # not "Junge"). Owner check 2026-11-30.
    def lookup(word, lang)
      dict = entries(lang)
      return nil if dict.empty?

      w = word.to_s
      return dict[w] if dict.key?(w)

      analyses = analyses(w)
      if w.match?(/\A[[:upper:]]/)
        # the word's own entry first ("museen"), unless it is the verb spelled the same ("bergen", to rescue, for "Bergen")
        own = dict[w.downcase]
        return own if own && !own.to_s.start_with?("to ") && !verb_gloss_fr?(own, lang)

        nouns = analyses.select { |a| a.role == :noun }.map(&:lemma)
        key = nouns.find { |l| dict.key?(l) } || nouns.map(&:downcase).find { |l| dict.key?(l) }
        return dict[key] if key
        return own if own

        key = analyses.map(&:lemma).find { |l| dict.key?(l) }
        return dict[key] if key

        # a plain ending strip only for nouns: it would turn "wegen" into "Weg"
        stem = ENDINGS.sort_by { |e| -e.size }.filter_map { |e| w.delete_suffix(e) if w.end_with?(e) && w.size - e.size >= 3 }.find { |s| dict.key?(s) }
        stem && dict[stem]
      else
        key = analyses.reject { |a| a.role == :noun }.map(&:lemma).find { |l| dict.key?(l) && l.match?(/\A[[:lower:]]/) }
        key && dict[key]
      end
    end

    # French verb glosses are infinitives (-er, -ir, -re, -oir): the same check as "to " in English, through the English entry of the word.
    def verb_gloss_fr?(gloss, lang)
      lang == "fr" && gloss.to_s.match?(/\A[[:alpha:]’'-]+(er|ir|re|oir)\z/)
    end

    def analyses(word)
      Grammar::Registry.current.inflector.analyze(word)
    rescue StandardError
      []
    end

    def lemmas(word)
      Grammar::Registry.current.inflector.analyze(word).map(&:lemma).uniq
    rescue StandardError
      []
    end
  end
end
