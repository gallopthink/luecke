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

    # Prepositions with a fixed case: their meaning, so the learner knows which one is meant; the case is the task (PREP.FEST.*)
    FIXED_MEANING = {
      "durch" => { "en" => "through", "fr" => "à travers / par" }, "für" => { "en" => "for", "fr" => "pour" },
      "gegen" => { "en" => "against", "fr" => "contre" }, "ohne" => { "en" => "without", "fr" => "sans" }, "um" => { "en" => "around", "fr" => "autour de" },
      "aus" => { "en" => "out of / from", "fr" => "de / hors de" }, "bei" => { "en" => "at / with (someone)", "fr" => "chez / auprès de" },
      "mit" => { "en" => "with", "fr" => "avec" }, "nach" => { "en" => "after / to", "fr" => "après / vers" }, "seit" => { "en" => "since", "fr" => "depuis" },
      "von" => { "en" => "from / of", "fr" => "de" }, "zu" => { "en" => "to", "fr" => "à / chez" }, "zum" => { "en" => "to", "fr" => "à" },
      "zur" => { "en" => "to", "fr" => "à" }, "beim" => { "en" => "at / while", "fr" => "chez / en" }, "vom" => { "en" => "from", "fr" => "du" },
      "gegenüber" => { "en" => "opposite / towards", "fr" => "en face de / envers" }, "außer" => { "en" => "except", "fr" => "sauf" },
      "wegen" => { "en" => "because of", "fr" => "à cause de" }, "trotz" => { "en" => "despite", "fr" => "malgré" },
      "während" => { "en" => "during", "fr" => "pendant" }, "statt" => { "en" => "instead of", "fr" => "au lieu de" },
      "anstatt" => { "en" => "instead of", "fr" => "au lieu de" }, "innerhalb" => { "en" => "within / inside", "fr" => "à l'intérieur de / en l'espace de" },
      "außerhalb" => { "en" => "outside", "fr" => "en dehors de" }, "aufgrund" => { "en" => "due to", "fr" => "en raison de" }
    }.freeze

    module_function

    # nil when the learner has no translation language or the gap has no hint
    def text(hint, lang)
      return nil if hint.nil? || !Glossary::LANGUAGES.key?(lang.to_s)

      hint = hint.transform_keys(&:to_s)
      if hint["kind"].to_s.start_with?("fest_")
        meaning = FIXED_MEANING.dig(hint["prep"].to_s, lang.to_s) or return nil
        gloss = hint["noun"].present? ? Glossary.lookup(hint["noun"], lang.to_s) : nil
        return [ meaning, gloss ].compact.join(" · ")
      end
      question = QUESTIONS.dig(hint["kind"], lang.to_s) or return nil
      gloss = hint["noun"].present? ? Glossary.lookup(hint["noun"], lang.to_s) : nil
      meaning = hint["kind"].to_s.start_with?("zeit_") ? TIME_MEANING.dig(hint["prep"].to_s, lang.to_s) : nil
      [ question, meaning, gloss ].compact.join(" · ")
    end
  end
end
