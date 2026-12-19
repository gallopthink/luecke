module Content
  # Why THIS preposition for a place (owner, 2026-12-19: "Wo? an + Dativ: „am Bahnhof“ — this does not let me understand why it is so"):
  # the question (Wo? Wohin? Woher?), the answer, and what the preposition means for places. Used by the preposition seeds
  # (script/grammar/prep_seeds.rb), the corpus importer and the migration that rewrote the old texts.
  module PrepWhy
    QUESTION = { "ort_wo" => "Wo?", "ort_wohin" => "Wohin?", "ort_woher" => "Woher?" }.freeze
    BASE = { "am" => "an", "ans" => "an", "im" => "in", "ins" => "in", "zum" => "zu", "zur" => "zu", "beim" => "bei", "vom" => "von", "aufs" => "auf" }.freeze
    MEANING = {
      "an" => "„an“: an der Seite, nicht drin. So: am Bahnhof, am Strand, an der Wand.",
      "in" => "„in“: drin, in einem Raum, Haus, Ort oder Land. So: im Kino, in der Stadt, in Köln.",
      "auf" => "„auf“: oben auf etwas, auf einer Party, auf der Arbeit. So: auf dem Tisch, auf der Party.",
      "bei" => "„bei“: bei einer Person oder in ihrem Laden, ihrer Praxis. So: beim Arzt, bei Oma.",
      "zu" => "„zu“: zu einer Person oder zu einem Ort, wo man etwas macht. So: zum Arzt, zur Bank.",
      "nach" => "„nach“: Städte und Länder ohne Artikel, und „nach Hause“.",
      "aus" => "„aus“: von drinnen nach draußen. So: aus dem Haus, aus Köln, aus Spanien.",
      "von" => "„von“: von einer Person, Party oder Arbeit, von einem Ort an der Seite. So: vom Arzt, vom Bahnhof."
    }.freeze
    HOME = { "zu Hause" => "Wo? „zu Hause“ (Wohin? „nach Hause“, Woher? „von zu Hause“).",
             "nach Hause" => "Wohin? „nach Hause“ (Wo? „zu Hause“, Woher? „von zu Hause“).",
             "von zu Hause" => "Woher? „von zu Hause“ (Wo? „zu Hause“, Wohin? „nach Hause“)." }.freeze

    module_function

    def place(kind, answer)
      answer = answer.to_s
      return HOME[answer] if HOME.key?(answer)

      prep = answer.split.first.to_s.downcase
      meaning = MEANING[BASE.fetch(prep, prep)]
      [ "#{QUESTION.fetch(kind, '')} „#{answer}“.".strip, meaning ].compact.join(" ")
    end
  end
end
