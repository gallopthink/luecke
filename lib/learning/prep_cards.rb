module Learning
  # Preposition drill cards that make the learner PRODUCE the article: "Wir laufen durch ___ Park. (der)" with all four forms to choose
  # from: der / den / dem / des (owner, 2026-12-03: "make it harder, offer 4 choices for all cases"). Every sentence has a masculine noun,
  # the only gender with four different forms. Where "zu dem", "bei dem", "in dem", "an dem" would be contracted in real German (zum, beim,
  # im, am), the sentence uses "dieser" instead (dieser / diesen / diesem / dieses). Wechselpräpositionen get a Wo? (Dativ) or a Wohin?
  # (Akkusativ) sentence. Same card format as PronounCards ("pron"). Pure.
  module PrepCards
    FORMS = { "der" => { "nom" => "der", "akk" => "den", "dat" => "dem", "gen" => "des" },
              "dieser" => { "nom" => "dieser", "akk" => "diesen", "dat" => "diesem", "gen" => "dieses" } }.freeze
    CASES = %w[nom akk dat gen].freeze
    # prep => [[case, sentence, determiner], ...]
    TEMPLATES = {
      "durch" => [ [ "akk", "Wir laufen durch ___ Park.", "der" ] ], "für" => [ [ "akk", "Das Geschenk ist für ___ Chef.", "der" ] ],
      "gegen" => [ [ "akk", "Viele sind gegen ___ Plan.", "der" ] ], "ohne" => [ [ "akk", "Ich gehe nie ohne ___ Schirm aus dem Haus.", "der" ] ],
      "um" => [ [ "akk", "Wir gehen noch einmal um ___ Block.", "der" ] ], "entlang" => [ [ "akk", "Wir fahren ___ Fluss entlang.", "der" ] ],
      "aus" => [ [ "dat", "Sie kommt gerade aus ___ Keller.", "der" ] ], "außer" => [ [ "dat", "Alle außer ___ Chef sind schon da.", "der" ] ],
      "bei" => [ [ "dat", "Ich war gestern bei ___ Arzt.", "dieser" ] ], "mit" => [ [ "dat", "Ich fahre mit ___ Zug nach Berlin.", "der" ] ],
      "nach" => [ [ "dat", "Nach ___ Termin gehen wir essen.", "der" ] ], "seit" => [ [ "dat", "Seit ___ Umzug wohne ich allein.", "der" ] ],
      "von" => [ [ "dat", "Ich habe einen Brief von ___ Vermieter bekommen.", "dieser" ] ], "zu" => [ [ "dat", "Morgen gehe ich zu ___ Friseur.", "dieser" ] ],
      "gegenüber" => [ [ "dat", "Die Apotheke liegt gegenüber ___ Bahnhof.", "der" ] ], "ab" => [ [ "dat", "Ab ___ Montag habe ich Urlaub.", "der" ] ],
      "gemäß" => [ [ "dat", "Gemäß ___ Vertrag zahlen wir monatlich.", "der" ] ],
      "wegen" => [ [ "gen", "Wegen ___ Regens bleiben wir zu Hause.", "der" ] ], "trotz" => [ [ "gen", "Trotz ___ Regens gehen wir spazieren.", "der" ] ],
      "während" => [ [ "gen", "Während ___ Urlaubs lese ich keine Mails.", "der" ] ], "statt" => [ [ "gen", "Statt ___ Busses nehmen wir ein Taxi.", "der" ] ],
      "aufgrund" => [ [ "gen", "Aufgrund ___ Streiks fällt der Zug aus.", "der" ] ], "innerhalb" => [ [ "gen", "Innerhalb ___ Monats ist alles fertig.", "der" ] ],
      "außerhalb" => [ [ "gen", "Außerhalb ___ Ortes ist es ruhiger.", "der" ] ], "angesichts" => [ [ "gen", "Angesichts ___ Regens bleiben wir drinnen.", "der" ] ],
      "mithilfe" => [ [ "gen", "Mithilfe ___ Computers geht es schneller.", "der" ] ], "anlässlich" => [ [ "gen", "Anlässlich ___ Geburtstags gibt es Kuchen.", "der" ] ],
      "infolge" => [ [ "gen", "Infolge ___ Unfalls gab es einen Stau.", "der" ] ], "mittels" => [ [ "gen", "Mittels ___ Antrags bekommen Sie das Geld.", "der" ] ],
      "zugunsten" => [ [ "gen", "Zugunsten ___ Vereins sammeln wir Geld.", "der" ] ], "hinsichtlich" => [ [ "gen", "Hinsichtlich ___ Vertrags habe ich eine Frage.", "der" ] ],
      "bezüglich" => [ [ "gen", "Bezüglich ___ Termins melde ich mich morgen.", "der" ] ],
      "an" => [ [ "dat", "Der Zettel klebt an ___ Schrank.", "dieser" ], [ "akk", "Ich klebe den Zettel an ___ Schrank.", "dieser" ] ],
      "auf" => [ [ "dat", "Das Buch liegt auf ___ Tisch.", "der" ], [ "akk", "Ich lege das Buch auf ___ Tisch.", "der" ] ],
      "hinter" => [ [ "dat", "Das Auto steht hinter ___ Baum.", "der" ], [ "akk", "Ich parke das Auto hinter ___ Baum.", "der" ] ],
      "in" => [ [ "dat", "Die Kinder spielen in ___ Garten.", "dieser" ], [ "akk", "Die Kinder laufen in ___ Garten.", "dieser" ] ],
      "neben" => [ [ "dat", "Der Stuhl steht neben ___ Schrank.", "der" ], [ "akk", "Ich stelle den Stuhl neben ___ Schrank.", "der" ] ],
      "über" => [ [ "dat", "Die Lampe hängt über ___ Tisch.", "der" ], [ "akk", "Ich hänge die Lampe über ___ Tisch.", "der" ] ],
      "unter" => [ [ "dat", "Die Katze schläft unter ___ Tisch.", "der" ], [ "akk", "Die Katze kriecht unter ___ Tisch.", "der" ] ],
      "vor" => [ [ "dat", "Ich warte vor ___ Eingang.", "der" ], [ "akk", "Ich stelle das Fahrrad vor ___ Eingang.", "der" ] ],
      "zwischen" => [ [ "dat", "Das Café liegt zwischen ___ Bahnhof und der Post.", "der" ], [ "akk", "Ich stelle das Rad zwischen ___ Baum und die Wand.", "der" ] ]
    }.freeze
    WECHSEL = %w[an auf hinter in neben über unter vor zwischen].freeze

    module_function

    def prep?(lemma) = TEMPLATES.key?(lemma.to_s)

    def card_for(lemma, rng: Random.new)
      list = TEMPLATES[lemma.to_s] or return nil
      kase, sentence, det = list.sample(random: rng)
      forms = FORMS.fetch(det)
      form = forms.fetch(kase)
      { "format" => "pron", "lemma" => lemma.to_s, "klass" => WECHSEL.include?(lemma.to_s) ? "wechsel" : kase, "form_case" => kase,
        "cases" => forms.invert, "sentence" => sentence, "person" => det, "form" => form,
        "options" => CASES.map { |c| forms.fetch(c) }, "full" => sentence.sub("___", form), "result" => nil, "answer" => nil }
    end
  end
end
