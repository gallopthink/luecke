module Content
  # The hint above a preposition gap, in the learner's own language (owner, 2026-12-19): the question the missing phrase answers and
  # what its noun means: "Where from? · shop". The German preposition and its case are still the learner's to find.
  module PrepHint
    QUESTIONS = {
      "ort_wo" => { "en" => "Where?", "fr" => "Où ?" },
      "ort_wohin" => { "en" => "Where to?", "fr" => "Où (direction) ?" },
      "ort_woher" => { "en" => "Where from?", "fr" => "D'où ?" },
      "zeit_punkt" => { "en" => "When?", "fr" => "Quand ?" },
      "zeit_dauer" => { "en" => "For / since how long?", "fr" => "Depuis / pendant combien de temps ?" }
    }.freeze

    # A time phrase can take several prepositions that all sound fine ("___ einer halben Stunde": in, nach): what the sentence means
    # tells which one (owner, 2026-12-20: "this could have also been nach … add a hint as to which is expected")
    TIME_MEANING = {
      "in" => { "en" => "from now", "fr" => "dans (à partir de maintenant)" }, "im" => { "en" => "in (month, season)", "fr" => "en (mois, saison)" },
      "nach" => { "en" => "after", "fr" => "après" }, "vor" => { "en" => "ago / before", "fr" => "il y a / avant" },
      "seit" => { "en" => "since / for (until now)", "fr" => "depuis" }, "für" => { "en" => "for (a planned time)", "fr" => "pour (durée prévue)" },
      "um" => { "en" => "at (clock time)", "fr" => "à (heure)" }, "am" => { "en" => "on (day, part of day)", "fr" => "le (jour, moment)" },
      "ab" => { "en" => "from … on", "fr" => "à partir de" }, "bis" => { "en" => "until", "fr" => "jusqu'à" },
      "während" => { "en" => "during", "fr" => "pendant" }, "zu" => { "en" => "at (festival)", "fr" => "à (fête)" }, "zum" => { "en" => "for / at", "fr" => "pour" },
      "innerhalb" => { "en" => "within", "fr" => "en l'espace de" }, "über" => { "en" => "over (a holiday)", "fr" => "pendant (fête)" }
    }.freeze

    module_function

    # nil when the learner has no translation language or the gap has no hint
    def text(hint, lang)
      return nil if hint.nil? || !Glossary::LANGUAGES.key?(lang.to_s)

      hint = hint.transform_keys(&:to_s)
      question = QUESTIONS.dig(hint["kind"], lang.to_s) or return nil
      gloss = hint["noun"].present? ? Glossary.lookup(hint["noun"], lang.to_s) : nil
      meaning = hint["kind"].to_s.start_with?("zeit_") ? TIME_MEANING.dig(hint["prep"].to_s, lang.to_s) : nil
      [ question, meaning, gloss ].compact.join(" · ")
    end
  end
end
