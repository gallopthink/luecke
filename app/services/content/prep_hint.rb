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

    module_function

    # nil when the learner has no translation language or the gap has no hint
    def text(hint, lang)
      return nil if hint.nil? || !Glossary::LANGUAGES.key?(lang.to_s)

      hint = hint.transform_keys(&:to_s)
      question = QUESTIONS.dig(hint["kind"], lang.to_s) or return nil
      gloss = hint["noun"].present? ? Glossary.lookup(hint["noun"], lang.to_s) : nil
      [ question, gloss ].compact.join(" · ")
    end
  end
end
