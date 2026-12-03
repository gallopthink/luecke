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
      "verstehen" => [ "akk", "Ich verstehe ___ gut." ], "vermissen" => [ "akk", "Ich vermisse ___ sehr." ],
      # more of the verb drill's words with a person as object (2026-12-03: the pronoun card is the useful one)
      "informieren" => [ "akk", "Ich informiere ___ morgen." ], "suchen" => [ "akk", "Ich suche ___ schon überall." ],
      "hören" => [ "akk", "Ich höre ___ schlecht." ], "finden" => [ "akk", "Ich finde ___ sehr nett." ],
      "brauchen" => [ "akk", "Ich brauche ___ morgen im Büro." ], "mögen" => [ "akk", "Ich mag ___ sehr." ],
      "einstellen" => [ "akk", "Wir stellen ___ ab Januar ein." ], "schützen" => [ "akk", "Ich schütze ___." ],
      "nerven" => [ "akk", "Das nervt ___ bestimmt." ], "stören" => [ "akk", "Die Musik stört ___ hoffentlich nicht." ],
      "ärgern" => [ "akk", "Der Lärm ärgert ___ jeden Abend." ], "enttäuschen" => [ "akk", "Die Nachricht enttäuscht ___ sicher." ],
      "langweilen" => [ "akk", "Der Film langweilt ___ bestimmt." ], "überraschen" => [ "akk", "Ich überrasche ___ zum Geburtstag." ],
      "trösten" => [ "akk", "Ich tröste ___ nach dem Streit." ], "umarmen" => [ "akk", "Ich umarme ___ zum Abschied." ],
      "beneiden" => [ "akk", "Ich beneide ___ um den Job." ],
      "passen" => [ "dat", "Der Termin passt ___ gut." ], "widersprechen" => [ "dat", "Ich widerspreche ___ ungern." ],
      "fehlen" => [ "dat", "Die Familie fehlt ___ sehr." ], "nützen" => [ "dat", "Der Kurs nützt ___ viel." ],
      "schaden" => [ "dat", "Zu viel Stress schadet ___." ], "zustimmen" => [ "dat", "Ich stimme ___ zu." ],
      "gelingen" => [ "dat", "Der Kuchen gelingt ___ immer." ], "auffallen" => [ "dat", "Der Fehler fällt ___ sofort auf." ],
      "raten" => [ "dat", "Ich rate ___ zur Vorsicht." ], "imponieren" => [ "dat", "Die Ruhe imponiert ___." ],
      "entsprechen" => [ "dat", "Die Stelle entspricht ___ genau." ], "absagen" => [ "dat", "Ich sage ___ leider ab." ],
      "verzeihen" => [ "dat", "Ich verzeihe ___ alles." ],
      # two objects: the person is the Dativ, the thing the Akkusativ
      "geben" => [ "datakk", "Ich gebe ___ das Buch." ], "schicken" => [ "datakk", "Ich schicke ___ die Datei." ],
      "zeigen" => [ "datakk", "Ich zeige ___ die Wohnung." ], "erklären" => [ "datakk", "Ich erkläre ___ die Aufgabe." ],
      "schenken" => [ "datakk", "Ich schenke ___ ein Buch." ], "empfehlen" => [ "datakk", "Ich empfehle ___ das Restaurant." ],
      "anbieten" => [ "datakk", "Ich biete ___ einen Kaffee an." ], "mitteilen" => [ "datakk", "Ich teile ___ das Ergebnis mit." ],
      "erlauben" => [ "datakk", "Ich erlaube ___ das gern." ], "leihen" => [ "datakk", "Ich leihe ___ mein Fahrrad." ],
      "bringen" => [ "datakk", "Ich bringe ___ einen Tee." ], "verkaufen" => [ "datakk", "Ich verkaufe ___ mein Auto." ],
      "schreiben" => [ "datakk", "Ich schreibe ___ eine Nachricht." ], "erzählen" => [ "datakk", "Ich erzähle ___ die Geschichte." ],
      "vorschlagen" => [ "datakk", "Ich schlage ___ einen Termin vor." ], "versprechen" => [ "datakk", "Ich verspreche ___ eine Antwort." ],
      "verbieten" => [ "datakk", "Ich verbiete ___ das Rauchen." ], "überweisen" => [ "datakk", "Ich überweise ___ das Geld." ],
      "vorwerfen" => [ "datakk", "Ich werfe ___ nichts vor." ]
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
      form_case = klass == "akk" ? "akk" : "dat" # with two objects (datakk) the person is the Dativ
      form = form_case == "dat" ? dat : akk
      { "format" => "pron", "lemma" => lemma.to_s, "klass" => klass, "form_case" => form_case, "sentence" => sentence, "person" => person, "form" => form,
        "options" => [ dat, akk ].shuffle(random: rng), "full" => sentence.sub("___", form), "result" => nil, "answer" => nil }
    end
  end
end
