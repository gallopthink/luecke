module Learning
  # Verb drill cards that make the learner PRODUCE the pronoun, not name the case: "Ich helfe ___ (du)" -> dir / dich. The learner's
  # history showed the abstract card ("helfen: Dativ?") is answered right while "Kannst du dich helfen?" keeps coming (dir: 13 of 13 wrong),
  # so the form is what has to be drilled, with Dativ and Akkusativ verbs mixed. Pure.
  #
  #   PronounCards.card_for("helfen", rng:) -> { "format" => "pron", "lemma" => "helfen", "klass" => "dat", "sentence" => "Ich helfe ___.",
  #                                              "person" => "du", "form" => "dir", "options" => ["dich", "dir"], "full" => "Ich helfe dir." }
  module PronounCards
    # verb => [case, sentence]. Subject "ich" (or a thing), so every person below can be the object.
    TEMPLATES = {
      "helfen" => [ "dat", "Ich helfe ___ gern." ], "danken" => [ "dat", "Ich danke ___ für die Hilfe." ],
      "antworten" => [ "dat", "Ich antworte ___ morgen." ], "gratulieren" => [ "dat", "Ich gratuliere ___ zum Geburtstag." ],
      "folgen" => [ "dat", "Ich folge ___ bis zum Bahnhof." ], "vertrauen" => [ "dat", "Ich vertraue ___ völlig." ],
      "zuhören" => [ "dat", "Ich höre ___ gern zu." ], "gefallen" => [ "dat", "Das Geschenk gefällt ___ bestimmt." ],
      "gehören" => [ "dat", "Das Fahrrad gehört ___." ], "begegnen" => [ "dat", "Ich begegne ___ fast jeden Morgen." ],
      "glauben" => [ "dat", "Ich glaube ___ kein Wort." ], "schmecken" => [ "dat", "Der Kuchen schmeckt ___ sicher." ],
      "einladen" => [ "akk", "Ich lade ___ zum Essen ein." ], "besuchen" => [ "akk", "Ich besuche ___ am Wochenende." ],
      "fragen" => [ "akk", "Ich frage ___ morgen." ], "unterstützen" => [ "akk", "Ich unterstütze ___ gern." ],
      "begleiten" => [ "akk", "Ich begleite ___ nach Hause." ], "anrufen" => [ "akk", "Ich rufe ___ heute Abend an." ],
      "kennen" => [ "akk", "Ich kenne ___ schon lange." ], "überzeugen" => [ "akk", "Ich überzeuge ___ bestimmt." ],
      "sehen" => [ "akk", "Ich sehe ___ morgen im Büro." ], "abholen" => [ "akk", "Ich hole ___ um acht ab." ],
      "verstehen" => [ "akk", "Ich verstehe ___ gut." ], "vermissen" => [ "akk", "Ich vermisse ___ sehr." ]
    }.freeze
    # person cue => [Dativ, Akkusativ]. wir/ihr are left out: "uns"/"euch" are the same in both cases, so there is nothing to decide.
    PERSONS = { "du" => %w[dir dich], "er" => %w[ihm ihn], "sie (Sg.)" => %w[ihr sie], "sie (Pl.)" => %w[ihnen sie], "Sie" => %w[Ihnen Sie] }.freeze

    module_function

    def verb?(lemma) = TEMPLATES.key?(lemma.to_s)

    def card_for(lemma, rng: Random.new)
      entry = TEMPLATES[lemma.to_s] or return nil
      klass, sentence = entry
      person = PERSONS.keys.sample(random: rng)
      dat, akk = PERSONS.fetch(person)
      form = klass == "dat" ? dat : akk
      { "format" => "pron", "lemma" => lemma.to_s, "klass" => klass, "sentence" => sentence, "person" => person, "form" => form,
        "options" => [ dat, akk ].shuffle(random: rng), "full" => sentence.sub("___", form), "result" => nil, "answer" => nil }
    end
  end
end
