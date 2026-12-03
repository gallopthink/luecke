module Learning
  # Preposition drill cards that make the learner PRODUCE the article, like the verb pronoun cards: "Wir laufen durch ___ Park. (der)"
  # -> den / dem. Akkusativ and Dativ prepositions offer the Akkusativ and the Dativ form, Genitiv prepositions the Genitiv and the Dativ
  # form (the everyday mistake: "wegen dem"), Wechselpräpositionen a Wo? (Dativ) or a Wohin? (Akkusativ) sentence. Pure.
  # The same card format as PronounCards ("pron"): sentence, cue in brackets, two forms, the right one in "form".
  module PrepCards
    ART = { "m" => { "nom" => "der", "akk" => "den", "dat" => "dem", "gen" => "des" },
            "f" => { "nom" => "die", "akk" => "die", "dat" => "der", "gen" => "der" },
            "n" => { "nom" => "das", "akk" => "das", "dat" => "dem", "gen" => "des" } }.freeze
    # prep => [[case, sentence, gender], ...]; feminine only where the two offered forms differ (f: die/der, never Genitiv vs Dativ)
    TEMPLATES = {
      "durch" => [ [ "akk", "Wir laufen durch ___ Park.", "m" ] ], "für" => [ [ "akk", "Das Geschenk ist für ___ Kollegin.", "f" ] ],
      "gegen" => [ [ "akk", "Viele sind gegen ___ Plan.", "m" ] ], "ohne" => [ [ "akk", "Ich gehe nie ohne ___ Schirm aus dem Haus.", "m" ] ],
      "um" => [ [ "akk", "Wir gehen noch einmal um ___ Block.", "m" ] ], "entlang" => [ [ "akk", "Wir fahren ___ Fluss entlang.", "m" ] ],
      "aus" => [ [ "dat", "Sie kommt gerade aus ___ Büro.", "n" ] ], "außer" => [ [ "dat", "Alle außer ___ Chef sind schon da.", "m" ] ],
      "bei" => [ [ "dat", "Ich arbeite bei ___ Stadt.", "f" ] ], "mit" => [ [ "dat", "Ich fahre mit ___ Zug nach Berlin.", "m" ] ],
      "nach" => [ [ "dat", "Nach ___ Termin gehen wir essen.", "m" ] ], "seit" => [ [ "dat", "Seit ___ Umzug wohne ich allein.", "m" ] ],
      "von" => [ [ "dat", "Ich habe einen Brief von ___ Bank bekommen.", "f" ] ], "zu" => [ [ "dat", "Morgen gehe ich zu ___ Arzt.", "m" ] ],
      "gegenüber" => [ [ "dat", "Die Apotheke liegt gegenüber ___ Bahnhof.", "m" ] ], "ab" => [ [ "dat", "Ab ___ Wochenende habe ich Zeit.", "n" ] ],
      "gemäß" => [ [ "dat", "Gemäß ___ Vertrag zahlen wir monatlich.", "m" ] ],
      "wegen" => [ [ "gen", "Wegen ___ Regens bleiben wir zu Hause.", "m" ] ], "trotz" => [ [ "gen", "Trotz ___ Regens gehen wir spazieren.", "m" ] ],
      "während" => [ [ "gen", "Während ___ Meetings bleibt das Handy aus.", "n" ] ], "statt" => [ [ "gen", "Statt ___ Busses nehmen wir ein Taxi.", "m" ] ],
      "aufgrund" => [ [ "gen", "Aufgrund ___ Streiks fällt der Zug aus.", "m" ] ], "innerhalb" => [ [ "gen", "Innerhalb ___ Jahres ist alles fertig.", "n" ] ],
      "außerhalb" => [ [ "gen", "Außerhalb ___ Zentrums ist es ruhiger.", "n" ] ], "angesichts" => [ [ "gen", "Angesichts ___ Wetters bleiben wir drinnen.", "n" ] ],
      "mithilfe" => [ [ "gen", "Mithilfe ___ Computers geht es schneller.", "m" ] ], "anlässlich" => [ [ "gen", "Anlässlich ___ Geburtstags gibt es Kuchen.", "m" ] ],
      "infolge" => [ [ "gen", "Infolge ___ Unfalls gab es einen Stau.", "m" ] ], "mittels" => [ [ "gen", "Mittels ___ Formulars beantragen Sie das.", "n" ] ],
      "zugunsten" => [ [ "gen", "Zugunsten ___ Vereins sammeln wir Geld.", "m" ] ], "hinsichtlich" => [ [ "gen", "Hinsichtlich ___ Vertrags habe ich eine Frage.", "m" ] ],
      "bezüglich" => [ [ "gen", "Bezüglich ___ Termins melde ich mich morgen.", "m" ] ],
      "an" => [ [ "dat", "Das Bild hängt an ___ Wand.", "f" ], [ "akk", "Ich hänge das Bild an ___ Wand.", "f" ] ],
      "auf" => [ [ "dat", "Das Buch liegt auf ___ Tisch.", "m" ], [ "akk", "Ich lege das Buch auf ___ Tisch.", "m" ] ],
      "hinter" => [ [ "dat", "Das Auto steht hinter ___ Haus.", "n" ], [ "akk", "Ich fahre das Auto hinter ___ Haus.", "n" ] ],
      "in" => [ [ "dat", "Ich bin gerade in ___ Küche.", "f" ], [ "akk", "Ich gehe kurz in ___ Küche.", "f" ] ],
      "neben" => [ [ "dat", "Der Stuhl steht neben ___ Schrank.", "m" ], [ "akk", "Ich stelle den Stuhl neben ___ Schrank.", "m" ] ],
      "über" => [ [ "dat", "Die Lampe hängt über ___ Tisch.", "m" ], [ "akk", "Ich hänge die Lampe über ___ Tisch.", "m" ] ],
      "unter" => [ [ "dat", "Die Katze schläft unter ___ Bett.", "n" ], [ "akk", "Die Katze kriecht unter ___ Bett.", "n" ] ],
      "vor" => [ [ "dat", "Ich warte vor ___ Kino.", "n" ], [ "akk", "Ich stelle das Fahrrad vor ___ Kino.", "n" ] ],
      "zwischen" => [ [ "dat", "Das Café liegt zwischen ___ Bahnhof und der Post.", "m" ], [ "akk", "Ich stelle das Rad zwischen ___ Baum und die Wand.", "m" ] ]
    }.freeze
    WECHSEL = %w[an auf hinter in neben über unter vor zwischen].freeze

    module_function

    def prep?(lemma) = TEMPLATES.key?(lemma.to_s)

    def card_for(lemma, rng: Random.new)
      list = TEMPLATES[lemma.to_s] or return nil
      kase, sentence, gender = list.sample(random: rng)
      other = kase == "dat" ? "akk" : "dat"
      art = ART.fetch(gender)
      form = art.fetch(kase)
      wrong = art.fetch(other)
      { "format" => "pron", "lemma" => lemma.to_s, "klass" => WECHSEL.include?(lemma.to_s) ? "wechsel" : kase, "form_case" => kase,
        "other_case" => other, "sentence" => sentence, "person" => art.fetch("nom"), "form" => form,
        "options" => [ form, wrong ].shuffle(random: rng), "full" => sentence.sub("___", form), "result" => nil, "answer" => nil }
    end
  end
end
