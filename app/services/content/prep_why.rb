module Content
  # Why THIS preposition for a place, and why this form (owner, 2026-12-19: "Wo? an + Dativ: „am Bahnhof“ — this does not let me
  # understand why it is so"; then "„ins Ausland“ … „in“: drin … im Kino — explanation is still confusing": a Wohin? answer explained
  # with "drin" and Wo? examples). Three short parts, all for the SAME question as the sentence:
  #   1. the answer and what the contraction stands for:      Wohin? „ins Ausland“ (ins = in das).
  #   2. the case and why:                                     „in“ + Wohin? → Akkusativ.
  #   3. what the preposition means for that question, with examples of that question only.
  # Used by the preposition seeds (script/grammar/prep_seeds.rb), the corpus importer and the migrations that rewrote the old texts.
  module PrepWhy
    QUESTION = { "ort_wo" => "Wo?", "ort_wohin" => "Wohin?", "ort_woher" => "Woher?" }.freeze
    CONTRACTION = { "am" => "an dem", "ans" => "an das", "im" => "in dem", "ins" => "in das", "zum" => "zu dem", "zur" => "zu der",
                    "beim" => "bei dem", "vom" => "von dem", "aufs" => "auf das" }.freeze
    WECHSEL = %w[an auf in].freeze
    DATIVE_ONLY = %w[zu bei von aus].freeze
    MEANING = {
      "ort_wo" => {
        "in" => "„in“: drin, in einem Raum, Haus, Ort oder Land. So: im Kino, in der Stadt, in Köln.",
        "an" => "„an“: direkt daneben, am Rand, nicht drin. So: am Bahnhof, am Strand, an der Wand.",
        "auf" => "„auf“: oben auf einer Fläche (auf dem Tisch, auf dem Balkon), bei Festen und Veranstaltungen (auf der Party, auf einem Konzert), auf offenen Plätzen und Inseln (auf dem Markt, auf der Straße, auf Mallorca), und: auf der Arbeit, auf der Post.",
        "bei" => "„bei“: bei einer Person oder in ihrem Laden, ihrer Praxis. So: beim Arzt, bei Oma, bei der Bank."
      },
      "ort_wohin" => {
        "in" => "„in“: hinein, in einen Raum, ein Haus oder ein Land mit Artikel. So: ins Kino, in die Stadt, in die Schweiz.",
        "an" => "„an“: bis an den Rand, nicht hinein. So: ans Meer, an den See, an die Wand.",
        "auf" => "„auf“: auf eine Fläche (auf den Tisch, auf den Balkon), zu Festen und Veranstaltungen (auf die Party, auf ein Konzert), auf offene Plätze und Inseln (auf den Markt, auf die Straße, auf eine Insel), und: auf die Post, auf die Toilette.",
        "zu" => "„zu“: zu einer Person oder zu einem Ort, wo man etwas macht, nicht hinein. So: zum Arzt, zur Bank, zur Arbeit.",
        "nach" => "„nach“: Städte und Länder ohne Artikel, und „nach Hause“. So: nach Köln, nach Spanien."
      },
      "ort_woher" => {
        "aus" => "„aus“: von drinnen heraus, auch aus einer Stadt oder einem Land. So: aus dem Haus, aus Köln, aus Spanien.",
        "von" => "„von“: von einer Person, einer Party oder der Arbeit, von einem Ort daneben. So: vom Arzt, von der Arbeit, vom Bahnhof."
      }
    }.freeze
    HOME = { "zu Hause" => "Wo? „zu Hause“ (Wohin? „nach Hause“, Woher? „von zu Hause“).",
             "nach Hause" => "Wohin? „nach Hause“ (Wo? „zu Hause“, Woher? „von zu Hause“).",
             "von zu Hause" => "Woher? „von zu Hause“ (Wo? „zu Hause“, Wohin? „nach Hause“)." }.freeze

    module_function

    def place(kind, answer)
      answer = answer.to_s
      return HOME[answer] if HOME.key?(answer)

      first = answer.split.first.to_s.downcase
      long = CONTRACTION[first]
      prep = long ? long.split.first : first
      question = QUESTION.fetch(kind, "")
      head = "#{question} „#{answer}“#{" (#{first} = #{long})" if long}.".strip
      [ head, case_part(kind, prep), MEANING.dig(kind, prep) ].compact.join(" ")
    end

    def case_part(kind, prep)
      if WECHSEL.include?(prep)
        kind == "ort_wohin" ? "„#{prep}“ + Wohin? → Akkusativ." : "„#{prep}“ + Wo? → Dativ."
      elsif DATIVE_ONLY.include?(prep)
        "„#{prep}“ → immer Dativ."
      end
    end
  end
end
