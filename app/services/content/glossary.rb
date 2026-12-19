module Content
  # The word popovers: a short translation of a German word in the learner's language (data/translations/<code>.yaml: lemma => gloss).
  # A word in a sentence is found by its own spelling, by the lemma the known forms give it (kleinen -> klein, Kollegen -> Kollege) and,
  # last, by a plain ending strip. Words without an entry (and the basic function words) get no popover.
  module Glossary
    LANGUAGES = { "en" => "English", "fr" => "Français" }.freeze
    ENDINGS = %w[n en e er es s st t te ten et].freeze
    TOKEN = /[[:alpha:]ÄÖÜäöüß-]+/

    # Grammar words: their translation shows on click, but a look-up does not turn them into vocabulary cards.
    FUNCTION_WORDS = %w[
      der die das den dem des ein eine einen einem einer eines kein keine keinen keinem keiner keines keins
      dieser diese dieses diesen diesem jeder jede jedes jeden jedem
      mein meine meinen meinem meiner meines dein deine deinen deinem deiner deines sein seine seinen seinem seiner seines
      ihr ihre ihren ihrem ihrer ihres unser unsere unseren unserem unserer unseres euer eure euren eurem eurer eures
      ich du er sie es wir mich dich ihn uns euch mir dir ihm ihnen sich man
      und oder aber denn dass daß ob wenn weil als wie so zu zum zur im am ins ans aufs ums vom beim
      ist bin bist sind seid war waren hat hatte hatten habe
    ].to_set.freeze

    module_function

    def function_word?(lemma) = FUNCTION_WORDS.include?(lemma.to_s.downcase)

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
    def lookup(word, lang) = resolve(word, lang)&.last

    # [dictionary key, translation] of a word, or nil: the key is the word as it is learned (Lernwort) when a learner looks it up.
    def resolve(word, lang)
      dict = entries(lang)
      return nil if dict.empty?

      w = word.to_s
      if dict.key?(w)
        # the form's own translation is shown ("notiert": notes down); the word learned is its infinitive when there is one (notieren)
        base = w.match?(/\A[[:lower:]]/) ? verb_guesses(w).find { |l| l != w && dict[l].to_s.then { |g| g.start_with?("to ") || verb_gloss_fr?(g, lang) } } : nil
        return [ base || w, dict[w] ]
      end

      analyses = analyses(w)
      if w.match?(/\A[[:upper:]]/)
        # the word's own entry first ("museen"), unless it is the verb spelled the same ("bergen", to rescue, for "Bergen")
        own = dict[w.downcase]
        return [ w.downcase, own ] if own && !own.to_s.start_with?("to ") && !verb_gloss_fr?(own, lang)

        nouns = analyses.select { |a| a.role == :noun }.map(&:lemma)
        key = nouns.find { |l| dict.key?(l) } || nouns.map(&:downcase).find { |l| dict.key?(l) }
        return [ key, dict[key] ] if key
        return [ w.downcase, own ] if own

        key = analyses.map(&:lemma).find { |l| dict.key?(l) }
        return [ key, dict[key] ] if key

        # a plain ending strip only for nouns: it would turn "wegen" into "Weg"
        stem = ENDINGS.sort_by { |e| -e.size }.filter_map { |e| w.delete_suffix(e) if w.end_with?(e) && w.size - e.size >= 3 }.find { |s| dict.key?(s) }
        stem && [ stem, dict[stem] ]
      else
        key = analyses.reject { |a| a.role == :noun }.map(&:lemma).find { |l| dict.key?(l) && l.match?(/\A[[:lower:]]/) }
        key ||= verb_guesses(w.downcase).find { |l| dict.key?(l) && dict[l].to_s.then { |g| g.start_with?("to ") || verb_gloss_fr?(g, lang) || lang != "en" } }
        key && [ key, dict[key] ]
      end
    end

    SEPARABLE = %w[zurück zusammen weiter fest los ab an auf aus bei ein mit nach vor weg zu her hin um].freeze

    # Infinitives a conjugated verb or a participle could come from (notiert -> notieren, gearbeitet -> arbeiten, aufgeräumt ->
    # aufräumen, arbeitest -> arbeiten). Regular verbs only; the dictionary decides which guess is a word (owner, 2026-12-13: "notiert is
    # not translated").
    def verb_guesses(w)
      out = []
      stems = [ w ]
      %w[test tet ten est st te et t en e n].each { |e| stems << w.delete_suffix(e) if w.end_with?(e) && w.size - e.size >= 3 }
      stems.each { |st| out << "#{st}en" << "#{st}n" }
      # participles: ge-...-t / ge-...-en, also after a separable prefix (auf-ge-räumt)
      SEPARABLE.map { |pre| [ pre, "#{pre}ge" ] }.push([ "", "ge" ]).each do |pre, with_ge|
        next unless w.start_with?(with_ge) && w.size > with_ge.size + 2

        core = w.delete_prefix(with_ge)
        %w[et t en].each { |e| out << "#{pre}#{core.delete_suffix(e)}en" if core.end_with?(e) && core.size - e.size >= 2 }
      end
      out.uniq
    end

    # French verb glosses are infinitives (-er, -ir, -re, -oir): the same check as "to " in English, through the English entry of the word.
    def verb_gloss_fr?(gloss, lang)
      lang == "fr" && gloss.to_s.match?(/\A[[:alpha:]’'-]+(er|ir|re|oir)\z/)
    end

    # The dictionary form of a capitalised word that has no translation yet ("Wegweisern" -> "Wegweiser"), or nil when it is not a
    # noun to look up: too short, a grammar word, or a sentence's first word that the word bank does not know as a noun.
    def pending_noun(word, first: false)
      w = word.to_s
      return nil unless w.match?(/\A[[:upper:]][[:lower:]ÄÖÜäöüß-]{2,}\z/) && !function_word?(w)

      nouns = analyses(w).select { |a| a.role == :noun }.map(&:lemma)
      return nil if first && nouns.empty?

      nouns.first || w
    end

    # Nouns clicked that had no translation (LookupsController): one per line, "lemma<TAB>word as clicked<TAB>time". Claude adds their
    # translations to data/translations/src/pending.txt (owner, 2026-12-19: "record every noun that is clicked but not translated yet").
    def pending_file = Rails.root.join(Rails.env.test? ? "tmp" : "storage", "untranslated_words.tsv")

    def record_pending!(lemma, word)
      file = pending_file
      return if file.file? && file.readlines(chomp: true).any? { |l| l.split("\t").first == lemma }

      File.open(file, "a") { |f| f.puts([ lemma, word.to_s.first(80), Time.current.iso8601 ].join("\t")) }
    rescue StandardError => e
      Rails.logger.warn("pending word not recorded: #{e.message}")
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
