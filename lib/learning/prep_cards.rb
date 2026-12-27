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
    # prep => [[case, sentence, determiner], ...]; three sentences per preposition, so a retry is another sentence (owner, 2026-12-06).
    # Wechselpräpositionen: ten or so, a position (stehen, liegen, sitzen, hängen) against a movement or placing (stellen, legen,
    # sich setzen, fahren, rollen), so the verb decides the case, not the memory of one sentence (owner, 2026-12-19: "ich parke das
    # Auto hinter den Baum, already shown quite a few times").
    TEMPLATES = {
      "durch" => [ [ "akk", "Wir laufen durch ___ Park.", "der" ], [ "akk", "Der Zug fährt durch ___ Tunnel.", "der" ], [ "akk", "Ich gehe kurz durch ___ Wald.", "der" ] ], "für" => [ [ "akk", "Das Geschenk ist für ___ Chef.", "der" ], [ "akk", "Wir sparen für ___ Urlaub.", "der" ], [ "akk", "Danke für ___ Hinweis!", "der" ] ],
      "gegen" => [ [ "akk", "Viele sind gegen ___ Plan.", "der" ], [ "akk", "Der Bus ist gegen ___ Baum gefahren.", "der" ], [ "akk", "Hast du etwas gegen ___ Husten?", "der" ] ], "ohne" => [ [ "akk", "Ich gehe nie ohne ___ Schirm aus dem Haus.", "der" ], [ "akk", "Ohne ___ Schlüssel komme ich nicht rein.", "der" ], [ "akk", "Ich fahre nie ohne ___ Helm Fahrrad.", "der" ] ],
      "um" => [ [ "akk", "Wir gehen noch einmal um ___ Block.", "der" ], [ "akk", "Die Katze läuft um ___ Tisch herum.", "der" ], [ "akk", "Wir sitzen alle um ___ Tisch.", "der" ] ], "entlang" => [ [ "akk", "Wir fahren ___ Fluss entlang.", "der" ], [ "akk", "Wir gehen ___ Strand entlang.", "der" ], [ "akk", "Der Weg führt ___ Kanal entlang.", "der" ] ],
      "aus" => [ [ "dat", "Sie kommt gerade aus ___ Keller.", "der" ], [ "dat", "Er nimmt das Handy aus ___ Rucksack.", "der" ], [ "dat", "Das Wasser kommt aus ___ Hahn.", "der" ] ], "außer" => [ [ "dat", "Alle außer ___ Chef sind schon da.", "der" ], [ "dat", "Außer ___ Hausmeister hat niemand einen Schlüssel.", "der" ], [ "dat", "Außer ___ Salat war alles lecker.", "der" ] ],
      "bei" => [ [ "dat", "Ich war gestern bei ___ Arzt.", "dieser" ], [ "dat", "Bei ___ Wetter bleibe ich zu Hause.", "dieser" ], [ "dat", "Ich arbeite schon lange bei ___ Verein.", "dieser" ] ], "mit" => [ [ "dat", "Ich fahre mit ___ Zug nach Berlin.", "der" ], [ "dat", "Ich schreibe mit ___ Kuli.", "der" ], [ "dat", "Sie spricht gerade mit ___ Chef.", "der" ] ],
      "nach" => [ [ "dat", "Nach ___ Termin gehen wir essen.", "der" ], [ "dat", "Nach ___ Film gehen wir nach Hause.", "der" ], [ "dat", "Nach ___ Frühstück fahre ich los.", "der" ] ], "seit" => [ [ "dat", "Seit ___ Umzug wohne ich allein.", "der" ], [ "dat", "Seit ___ Sommer lerne ich Deutsch.", "der" ], [ "dat", "Seit ___ Unfall fährt er vorsichtig.", "der" ] ],
      "von" => [ [ "dat", "Ich habe einen Brief von ___ Vermieter bekommen.", "dieser" ], [ "dat", "Ich habe von ___ Plan noch nichts gehört.", "dieser" ], [ "dat", "Die Fotos sind von ___ Urlaub in Italien.", "dieser" ] ], "zu" => [ [ "dat", "Morgen gehe ich zu ___ Friseur.", "dieser" ], [ "dat", "Wie komme ich zu ___ Bahnhof?", "dieser" ], [ "dat", "Ich gratuliere dir zu ___ Erfolg.", "dieser" ] ],
      "gegenüber" => [ [ "dat", "Die Apotheke liegt gegenüber ___ Bahnhof.", "der" ], [ "dat", "Das Hotel liegt gegenüber ___ Park.", "der" ], [ "dat", "Er sitzt gegenüber ___ Eingang.", "der" ] ], "ab" => [ [ "dat", "Ab ___ Montag habe ich Urlaub.", "der" ], [ "dat", "Ab ___ Herbst arbeite ich in Köln.", "der" ], [ "dat", "Der Bus fährt ab ___ Hauptbahnhof.", "der" ] ],
      "gemäß" => [ [ "dat", "Gemäß ___ Vertrag zahlen wir monatlich.", "der" ], [ "dat", "Gemäß ___ Plan sind wir im Juni fertig.", "der" ], [ "dat", "Gemäß ___ Beschluss beginnt die Sitzung um neun.", "der" ] ],
      "wegen" => [ [ "gen", "Wegen ___ Regens bleiben wir zu Hause.", "der" ], [ "gen", "Wegen ___ Staus kommen wir zu spät.", "der" ], [ "gen", "Wegen ___ Streiks fährt heute kein Bus.", "der" ] ], "trotz" => [ [ "gen", "Trotz ___ Regens gehen wir spazieren.", "der" ], [ "gen", "Trotz ___ Lärms konnte ich schlafen.", "der" ], [ "gen", "Trotz ___ Staus waren wir pünktlich.", "der" ] ],
      "während" => [ [ "gen", "Während ___ Urlaubs lese ich keine Mails.", "der" ], [ "gen", "Während ___ Unterrichts ist das Handy aus.", "der" ], [ "gen", "Während ___ Fluges habe ich geschlafen.", "der" ] ], "statt" => [ [ "gen", "Statt ___ Busses nehmen wir ein Taxi.", "der" ], [ "gen", "Statt ___ Kaffees trinke ich heute Tee.", "der" ], [ "gen", "Statt ___ Briefs schicke ich eine Mail.", "der" ] ],
      "aufgrund" => [ [ "gen", "Aufgrund ___ Streiks fällt der Zug aus.", "der" ], [ "gen", "Aufgrund ___ Nebels landet das Flugzeug später.", "der" ], [ "gen", "Aufgrund ___ Feiertags ist das Geschäft zu.", "der" ] ], "innerhalb" => [ [ "gen", "Innerhalb ___ Monats ist alles fertig.", "der" ], [ "gen", "Innerhalb ___ Zeitraums müssen Sie zahlen.", "der" ], [ "gen", "Innerhalb ___ Ortes gilt Tempo 50.", "der" ] ],
      "außerhalb" => [ [ "gen", "Außerhalb ___ Ortes ist es ruhiger.", "der" ], [ "gen", "Außerhalb ___ Zentrums sind die Mieten günstiger.", "der" ], [ "gen", "Außerhalb ___ Unterrichts treffen wir uns oft.", "der" ] ], "angesichts" => [ [ "gen", "Angesichts ___ Regens bleiben wir drinnen.", "der" ], [ "gen", "Angesichts ___ Preises kaufe ich das nicht.", "der" ], [ "gen", "Angesichts ___ Erfolgs feiern wir.", "der" ] ],
      "mithilfe" => [ [ "gen", "Mithilfe ___ Computers geht es schneller.", "der" ], [ "gen", "Mithilfe ___ Stadtplans finden wir das Hotel.", "der" ], [ "gen", "Mithilfe ___ Hausmeisters öffnen wir die Tür.", "der" ] ], "anlässlich" => [ [ "gen", "Anlässlich ___ Geburtstags gibt es Kuchen.", "der" ], [ "gen", "Anlässlich ___ Besuchs gibt es ein Fest.", "der" ], [ "gen", "Anlässlich ___ Abschieds hält sie eine Rede.", "der" ] ],
      "infolge" => [ [ "gen", "Infolge ___ Unfalls gab es einen Stau.", "der" ], [ "gen", "Infolge ___ Sturms fiel der Strom aus.", "der" ], [ "gen", "Infolge ___ Fehlers mussten wir neu anfangen.", "der" ] ], "mittels" => [ [ "gen", "Mittels ___ Antrags bekommen Sie das Geld.", "der" ], [ "gen", "Mittels ___ Codes öffnen Sie die Tür.", "der" ], [ "gen", "Mittels ___ Schlüssels öffnen Sie den Schrank.", "der" ] ],
      "zugunsten" => [ [ "gen", "Zugunsten ___ Vereins sammeln wir Geld.", "der" ], [ "gen", "Der Richter entschied zugunsten ___ Mieters.", "der" ], [ "gen", "Zugunsten ___ Umweltschutzes fahren wir Rad.", "der" ] ], "hinsichtlich" => [ [ "gen", "Hinsichtlich ___ Vertrags habe ich eine Frage.", "der" ], [ "gen", "Hinsichtlich ___ Preises sind wir flexibel.", "der" ], [ "gen", "Hinsichtlich ___ Termins gibt es noch Fragen.", "der" ] ],
      "bezüglich" => [ [ "gen", "Bezüglich ___ Termins melde ich mich morgen.", "der" ], [ "gen", "Bezüglich ___ Antrags rufe ich Sie an.", "der" ], [ "gen", "Bezüglich ___ Urlaubs spreche ich mit dem Chef.", "der" ] ],
      "an" => [ [ "dat", "Der Zettel klebt an ___ Schrank.", "dieser" ], [ "akk", "Ich klebe den Zettel an ___ Schrank.", "dieser" ], [ "dat", "Der Mantel hängt an ___ Haken.", "dieser" ], [ "akk", "Ich hänge den Mantel an ___ Haken.", "dieser" ], [ "dat", "Das Bild hängt an ___ Spiegel.", "dieser" ], [ "akk", "Ich hänge das Bild an ___ Spiegel.", "dieser" ], [ "dat", "Das Fahrrad lehnt an ___ Zaun.", "dieser" ], [ "akk", "Ich lehne das Fahrrad an ___ Zaun.", "dieser" ], [ "dat", "Wir sitzen an ___ Tisch und essen.", "dieser" ], [ "akk", "Wir setzen uns an ___ Tisch.", "dieser" ] ],
      "auf" => [ [ "dat", "Das Buch liegt auf ___ Tisch.", "der" ], [ "akk", "Ich lege das Buch auf ___ Tisch.", "der" ], [ "dat", "Der Laptop steht auf ___ Schreibtisch.", "der" ], [ "akk", "Ich stelle den Laptop auf ___ Schreibtisch.", "der" ], [ "dat", "Die Katze sitzt auf ___ Stuhl.", "der" ], [ "akk", "Die Katze springt auf ___ Stuhl.", "der" ], [ "dat", "Der Topf steht auf ___ Herd.", "der" ], [ "akk", "Ich stelle den Topf auf ___ Herd.", "der" ], [ "dat", "Wir wohnen auf ___ Berg.", "der" ], [ "akk", "Wir wandern auf ___ Berg.", "der" ] ],
      "hinter" => [ [ "dat", "Das Auto steht hinter ___ Baum.", "der" ], [ "akk", "Ich parke das Auto hinter ___ Baum.", "der" ], [ "dat", "Der Ball liegt hinter ___ Schrank.", "der" ], [ "akk", "Der Ball rollt hinter ___ Schrank.", "der" ], [ "dat", "Das Fahrrad steht hinter ___ Zaun.", "der" ], [ "akk", "Ich stelle das Fahrrad hinter ___ Zaun.", "der" ], [ "dat", "Die Kabel liegen hinter ___ Fernseher.", "der" ], [ "akk", "Ich schiebe die Kabel hinter ___ Fernseher.", "der" ], [ "dat", "Die Chefin sitzt hinter ___ Schreibtisch.", "der" ], [ "akk", "Die Chefin setzt sich hinter ___ Schreibtisch.", "der" ], [ "dat", "Der Parkplatz ist hinter ___ Supermarkt.", "der" ], [ "akk", "Er fährt den Lieferwagen hinter ___ Supermarkt.", "der" ], [ "dat", "Die Sonne steht schon tief hinter ___ Berg.", "der" ], [ "akk", "Die Sonne verschwindet hinter ___ Berg.", "der" ] ],
      "in" => [ [ "dat", "Die Kinder spielen in ___ Garten.", "dieser" ], [ "akk", "Die Kinder laufen in ___ Garten.", "dieser" ], [ "dat", "Der Schlüssel ist in ___ Rucksack.", "dieser" ], [ "akk", "Ich stecke den Schlüssel in ___ Rucksack.", "dieser" ], [ "dat", "Die Milch steht in ___ Kühlschrank.", "dieser" ], [ "akk", "Ich stelle die Milch in ___ Kühlschrank.", "dieser" ], [ "dat", "Die Koffer sind in ___ Kofferraum.", "dieser" ], [ "akk", "Ich lege die Koffer in ___ Kofferraum.", "dieser" ], [ "dat", "Die Post liegt in ___ Briefkasten.", "dieser" ], [ "akk", "Ich werfe den Brief in ___ Briefkasten.", "dieser" ] ],
      "neben" => [ [ "dat", "Der Stuhl steht neben ___ Schrank.", "der" ], [ "akk", "Ich stelle den Stuhl neben ___ Schrank.", "der" ], [ "dat", "Der Drucker steht neben ___ Computer.", "der" ], [ "akk", "Ich stelle den Drucker neben ___ Computer.", "der" ], [ "dat", "Die Lampe steht neben ___ Sessel.", "der" ], [ "akk", "Ich stelle die Lampe neben ___ Sessel.", "der" ], [ "dat", "Der Briefkasten hängt neben ___ Eingang.", "der" ], [ "dat", "Der Bäcker ist neben ___ Supermarkt.", "der" ], [ "akk", "Der Bus hält neben ___ Supermarkt.", "der" ], [ "akk", "Ich setze mich neben ___ Kollegen.", "der" ] ],
      "über" => [ [ "dat", "Die Lampe hängt über ___ Tisch.", "der" ], [ "akk", "Ich hänge die Lampe über ___ Tisch.", "der" ], [ "dat", "Das Regal hängt über ___ Schreibtisch.", "der" ], [ "akk", "Ich hänge das Regal über ___ Schreibtisch.", "der" ], [ "dat", "Die Lampe hängt über ___ Herd.", "der" ], [ "dat", "Ein Vogel kreist über ___ Garten.", "der" ], [ "akk", "Der Vogel fliegt über ___ Garten.", "der" ], [ "dat", "Die Brücke führt hoch über ___ Fluss.", "der" ], [ "akk", "Wir fahren über ___ Fluss.", "der" ], [ "akk", "Er springt über ___ Zaun.", "der" ] ],
      "unter" => [ [ "dat", "Die Katze schläft unter ___ Tisch.", "der" ], [ "akk", "Die Katze kriecht unter ___ Tisch.", "der" ], [ "dat", "Die Schuhe stehen unter ___ Stuhl.", "der" ], [ "akk", "Ich stelle die Schuhe unter ___ Stuhl.", "der" ], [ "dat", "Der Schlüssel liegt unter ___ Teppich.", "der" ], [ "dat", "Der Hund liegt unter ___ Schreibtisch.", "der" ], [ "akk", "Der Hund legt sich unter ___ Schreibtisch.", "der" ], [ "dat", "Das Geschenk liegt unter ___ Baum.", "der" ], [ "akk", "Ich lege das Geschenk unter ___ Baum.", "der" ], [ "akk", "Der Ball rollt unter ___ Schrank.", "der" ] ],
      "vor" => [ [ "dat", "Ich warte vor ___ Eingang.", "der" ], [ "akk", "Ich stelle das Fahrrad vor ___ Eingang.", "der" ], [ "dat", "Das Taxi wartet vor ___ Bahnhof.", "der" ], [ "akk", "Das Taxi fährt vor ___ Bahnhof.", "der" ], [ "dat", "Der Lieferwagen steht vor ___ Laden.", "der" ], [ "akk", "Er stellt den Lieferwagen vor ___ Laden.", "der" ], [ "dat", "Die Schuhe stehen vor ___ Eingang.", "der" ], [ "akk", "Ich stelle die Schuhe vor ___ Eingang.", "der" ], [ "dat", "Sie steht lange vor ___ Spiegel.", "der" ], [ "akk", "Sie stellt sich vor ___ Spiegel.", "der" ] ],
      "zwischen" => [ [ "dat", "Das Café liegt zwischen ___ Bahnhof und der Post.", "der" ], [ "akk", "Ich stelle das Rad zwischen ___ Baum und die Wand.", "der" ], [ "dat", "Der Park liegt zwischen ___ Fluss und der Altstadt.", "der" ], [ "akk", "Ich lege das Handy zwischen ___ Laptop und die Tasse.", "der" ], [ "dat", "Der Stuhl steht zwischen ___ Tisch und der Wand.", "der" ], [ "akk", "Ich stelle den Stuhl zwischen ___ Tisch und die Wand.", "der" ], [ "dat", "Der Brief liegt zwischen ___ Kalender und den Büchern.", "der" ], [ "akk", "Ich lege den Brief zwischen ___ Kalender und die Bücher.", "der" ] ]
    }.merge(
      # more sentences for the prepositions with only three of their own and (almost) none in the corpus, so the same one does not keep
      # coming back (owner, 2026-12-19: "its always gemäß dem Vertrag? don't you have more sentences with gemäß??")
      {
      "gemäß" => [
        [ "dat", "Gemäß ___ Fahrplan fährt der Bus um acht.", "der" ],
        [ "dat", "Gemäß ___ Mietvertrag ist Rauchen im Haus verboten.", "der" ],
        [ "dat", "Gemäß ___ Wetterbericht regnet es morgen.", "der" ],
        [ "dat", "Gemäß ___ Arbeitsvertrag habe ich dreißig Tage Urlaub.", "der" ],
        [ "dat", "Gemäß ___ Vorschlag des Chefs fangen wir früher an.", "der" ],
        [ "dat", "Gemäß ___ Bericht der Polizei war die Straße nass.", "der" ],
        [ "dat", "Gemäß ___ Wunsch des Kunden liefern wir am Montag.", "der" ],
        [ "dat", "Der Zug fährt pünktlich ___ Fahrplan gemäß.", "der" ],
        [ "dat", "Gemäß ___ Rat des Arztes bleibe ich im Bett.", "der" ],
        [ "dat", "Gemäß ___ Zeitplan sind wir schon fertig.", "der" ]
      ],
      "entlang" => [
        [ "akk", "Wir gehen ___ Fluss entlang.", "der" ],
        [ "akk", "Sie joggt jeden Morgen ___ Strand entlang.", "der" ],
        [ "akk", "Wir fahren mit dem Rad ___ Rhein entlang.", "der" ],
        [ "akk", "Geh einfach ___ Weg entlang.", "der" ],
        [ "akk", "Die Kinder laufen ___ Zaun entlang.", "der" ],
        [ "akk", "Wir spazieren ___ Bach entlang.", "der" ],
        [ "akk", "Der Radweg führt ___ See entlang.", "der" ]
      ],
      "außer" => [
        [ "dat", "Außer ___ Hund wohnt niemand bei mir.", "der" ],
        [ "dat", "Außer ___ Chef sind alle schon da.", "der" ],
        [ "dat", "Außer ___ Kuchen haben wir nichts gegessen.", "der" ],
        [ "dat", "Alle Läden sind zu, außer ___ Supermarkt.", "der" ],
        [ "dat", "Außer ___ Bruder kenne ich hier niemanden.", "der" ]
      ],
      "ab" => [
        [ "dat", "Ab ___ Sommer wohnen wir in Köln.", "der" ],
        [ "dat", "Der Bus fährt ab ___ Bahnhof.", "der" ],
        [ "dat", "Ab ___ Herbst lerne ich Spanisch.", "der" ],
        [ "dat", "Ab ___ Abend ist das Büro geschlossen.", "der" ],
        [ "dat", "Ab ___ Mittag ist der Laden zu.", "der" ],
        [ "dat", "Ab ___ Nachmittag regnet es.", "der" ]
      ],
      "statt" => [
        [ "gen", "Statt ___ Kaffees trinke ich lieber Tee.", "der" ],
        [ "gen", "Statt ___ Briefs schreibe ich eine Mail.", "der" ],
        [ "gen", "Statt ___ Kuchens gibt es heute Obst.", "der" ],
        [ "gen", "Statt ___ Busses fährt heute ein Taxi.", "der" ],
        [ "gen", "Statt ___ Urlaubs am Meer bleiben wir zu Hause.", "der" ]
      ],
      "aufgrund" => [
        [ "gen", "Aufgrund ___ Regens fällt das Spiel aus.", "der" ],
        [ "gen", "Aufgrund ___ Unfalls ist die Straße gesperrt.", "der" ],
        [ "gen", "Aufgrund ___ Schnees kommt der Zug später.", "der" ],
        [ "gen", "Aufgrund ___ Fehlers müssen wir neu rechnen.", "der" ],
        [ "gen", "Aufgrund ___ Termins kann ich nicht kommen.", "der" ],
        [ "gen", "Aufgrund ___ Sturms bleiben die Schulen zu.", "der" ]
      ],
      "innerhalb" => [
        [ "gen", "Innerhalb ___ Monats bekommen Sie eine Antwort.", "der" ],
        [ "gen", "Innerhalb ___ Zentrums fahren keine Autos.", "der" ],
        [ "gen", "Innerhalb ___ Vereins kennt jeder jeden.", "der" ],
        [ "gen", "Innerhalb ___ Kurses lernen wir viel.", "der" ],
        [ "gen", "Innerhalb ___ Gartens spielen die Kinder.", "der" ],
        [ "gen", "Innerhalb ___ Termins klären wir alles.", "der" ],
        [ "gen", "Innerhalb ___ Parks fahren keine Autos.", "der" ]
      ],
      "außerhalb" => [
        [ "gen", "Wir wohnen außerhalb ___ Zentrums.", "der" ],
        [ "gen", "Außerhalb ___ Parks ist es laut.", "der" ],
        [ "gen", "Außerhalb ___ Urlaubs habe ich wenig Zeit.", "der" ],
        [ "gen", "Der Flughafen liegt außerhalb ___ Ortes.", "der" ],
        [ "gen", "Außerhalb ___ Gartens ist es laut.", "der" ],
        [ "gen", "Außerhalb ___ Kurses sprechen wir Deutsch.", "der" ]
      ],
      "angesichts" => [
        [ "gen", "Angesichts ___ Regens bleiben wir drinnen.", "der" ],
        [ "gen", "Angesichts ___ Staus nehmen wir die Bahn.", "der" ],
        [ "gen", "Angesichts ___ Preises kaufe ich das nicht.", "der" ],
        [ "gen", "Angesichts ___ Fehlers entschuldigt er sich.", "der" ],
        [ "gen", "Angesichts ___ Termins müssen wir uns beeilen.", "der" ],
        [ "gen", "Angesichts ___ Schnees fahren wir langsam.", "der" ],
        [ "gen", "Angesichts ___ Erfolgs feiern wir heute.", "der" ]
      ],
      "mithilfe" => [
        [ "gen", "Mithilfe ___ Lehrers hat er die Prüfung bestanden.", "der" ],
        [ "gen", "Mithilfe ___ Nachbarn haben wir das Sofa getragen.", "der" ],
        [ "gen", "Mithilfe ___ Kollegen bin ich schneller fertig.", "der" ],
        [ "gen", "Mithilfe ___ Arztes geht es ihr besser.", "der" ],
        [ "gen", "Mithilfe ___ Freundes geht der Umzug schnell.", "der" ],
        [ "gen", "Mithilfe ___ Plans finden wir die Straße.", "der" ]
      ],
      "anlässlich" => [
        [ "gen", "Anlässlich ___ Geburtstags feiern wir am Samstag.", "der" ],
        [ "gen", "Anlässlich ___ Besuchs räumen wir auf.", "der" ],
        [ "gen", "Anlässlich ___ Feiertags ist das Geschäft zu.", "der" ],
        [ "gen", "Anlässlich ___ Abschieds gehen wir essen.", "der" ],
        [ "gen", "Anlässlich ___ Umzugs machen wir eine Party.", "der" ],
        [ "gen", "Anlässlich ___ Erfolgs trinken wir Sekt.", "der" ]
      ],
      "infolge" => [
        [ "gen", "Infolge ___ Regens ist der Keller nass.", "der" ],
        [ "gen", "Infolge ___ Streiks fällt der Unterricht aus.", "der" ],
        [ "gen", "Infolge ___ Schnees bleiben die Busse stehen.", "der" ],
        [ "gen", "Infolge ___ Staus kam er zu spät.", "der" ],
        [ "gen", "Infolge ___ Krieges flohen viele Menschen.", "der" ],
        [ "gen", "Infolge ___ Unfalls war die Autobahn gesperrt.", "der" ]
      ],
      "mittels" => [
        [ "gen", "Mittels ___ Schlüssels öffnet er die Tür.", "der" ],
        [ "gen", "Mittels ___ Computers rechnen wir alles nach.", "der" ],
        [ "gen", "Mittels ___ Codes kommen Sie ins Haus.", "der" ],
        [ "gen", "Mittels ___ Tests finden wir den Fehler.", "der" ],
        [ "gen", "Mittels ___ Antrags bekommen Sie das Geld.", "der" ],
        [ "gen", "Mittels ___ Plans finden wir den Weg.", "der" ]
      ],
      "zugunsten" => [
        [ "gen", "Zugunsten ___ Kindergartens spenden wir Geld.", "der" ],
        [ "gen", "Das Gericht entschied zugunsten ___ Arbeiters.", "der" ],
        [ "gen", "Er verzichtet zugunsten ___ Bruders auf das Haus.", "der" ],
        [ "gen", "Er verzichtet zugunsten ___ Freundes auf den Platz.", "der" ],
        [ "gen", "Der Chef entschied zugunsten ___ Kunden.", "der" ],
        [ "gen", "Das Spiel endet zugunsten ___ Gegners.", "der" ]
      ],
      "hinsichtlich" => [
        [ "gen", "Hinsichtlich ___ Preises sind wir uns einig.", "der" ],
        [ "gen", "Hinsichtlich ___ Termins schreibe ich Ihnen morgen.", "der" ],
        [ "gen", "Hinsichtlich ___ Vertrags habe ich noch Fragen.", "der" ],
        [ "gen", "Hinsichtlich ___ Urlaubs entscheidet der Chef.", "der" ],
        [ "gen", "Hinsichtlich ___ Plans gibt es noch Probleme.", "der" ],
        [ "gen", "Hinsichtlich ___ Umzugs brauchen wir Hilfe.", "der" ]
      ],
      "bezüglich" => [
        [ "gen", "Bezüglich ___ Vertrags rufe ich Sie morgen an.", "der" ],
        [ "gen", "Bezüglich ___ Preises fragen Sie bitte den Chef.", "der" ],
        [ "gen", "Ich habe eine Frage bezüglich ___ Kurses.", "der" ],
        [ "gen", "Bezüglich ___ Umzugs melde ich mich später.", "der" ],
        [ "gen", "Bezüglich ___ Fehlers haben wir eine Lösung.", "der" ],
        [ "gen", "Bezüglich ___ Plans sprechen wir am Montag.", "der" ]
      ],
      # gegenüber came back as the same few sentences (owner, 2026-12-27: "too few gegenüber, so this way too many times")
      "gegenüber" => [
        [ "dat", "Die Bäckerei ist gegenüber ___ Supermarkt.", "der" ],
        [ "dat", "Wir wohnen direkt gegenüber ___ Bahnhof.", "der" ],
        [ "dat", "Mein Büro liegt gegenüber ___ Aufzug.", "der" ],
        [ "dat", "Der Parkplatz ist gegenüber ___ Friedhof.", "der" ],
        [ "dat", "Das Kino liegt gegenüber ___ Dom.", "der" ],
        [ "dat", "Er ist immer fair gegenüber ___ Kunden.", "der" ],
        [ "dat", "Sie ist sehr freundlich gegenüber ___ Nachbarn.", "der" ],
        [ "dat", "Er hat großen Respekt gegenüber ___ Lehrer.", "der" ],
        [ "dat", "Wir haben einen Vorteil gegenüber ___ Konkurrenten.", "der" ],
        [ "dat", "Der Kiosk steht gegenüber ___ Eingang.", "der" ],
        [ "dat", "Er war ehrlich gegenüber ___ Chef.", "der" ]
      ]
      }
    ) { |_, own, more| own + more }.freeze
    WECHSEL = %w[an auf hinter in neben über unter vor zwischen].freeze

    module_function

    def prep?(lemma) = TEMPLATES.key?(lemma.to_s)

    # Corpus sentences (data/prep_case_corpus.tsv, script/grammar/prep_case_corpus.py): prep => [[case, sentence, determiner], ...]
    def corpus
      @corpus ||= begin
        path = File.expand_path("../../data/prep_case_corpus.tsv", __dir__)
        File.exist?(path) ? File.readlines(path, chomp: true).reject { |l| l.start_with?("#") || l.strip.empty? }
                                  .map { |l| l.split("\t", 4) }.group_by(&:first).transform_values { |v| v.map { |_, c, d, t| [ c, t, d ] } } : {}
      end
    end

    # The hand-written sentences half the time (their verbs show the case most clearly), real corpus sentences the other half; for a
    # Wechselpräposition first Dativ or Akkusativ at even odds, so a preposition with many "Wo?" sentences in the corpus is not all Dativ.
    def pick(lemma, rng)
      own = TEMPLATES[lemma] or return nil
      found = corpus.fetch(lemma, [])
      # every sentence equally often, own and corpus together: with three own sentences and a coin toss, a preposition with few corpus
      # sentences came back as the same three (owner, 2026-12-27); near-copies (Fluss / Fluß) count once
      pool = (own + found).uniq { |_, text, _| text.downcase.tr("ß", "s").gsub("ss", "s") }
      if WECHSEL.include?(lemma)
        kase = %w[dat akk].sample(random: rng)
        pool = pool.select { |c, _, _| c == kase }.presence || own.select { |c, _, _| c == kase }.presence || pool
      end
      pool.sample(random: rng)
    end

    # One whole example sentence for the preposition, a different one each time ("Gemäß dem Fahrplan fährt der Bus um acht."), for the
    # correction of a case card; nil for a word without sentences here.
    def example(lemma, rng: Random.new)
      card = card_for(lemma, rng: rng) or return nil
      card["sentence"].sub("___", card["form"])
    end

    def card_for(lemma, rng: Random.new)
      picked = pick(lemma.to_s, rng) or return nil
      kase, sentence, det = picked
      forms = FORMS.fetch(det)
      person = det
      # the noun goes into the gap with the article: "Mithilfe ___ Computers" gave the Genitiv away by the -s (owner, 2026-12-13: "still
      # gives the Genitiv away"). The choices are whole phrases: der Computer / den Computer / dem Computer / des Computers.
      if (noun = gap_noun(sentence, kase))
        nom, word, by_case = noun
        sentence = sentence.sub(/___ #{Regexp.escape(word)}/, "___")
        forms = CASES.to_h { |c| [ c, "#{forms.fetch(c)} #{by_case.fetch(c)}" ] }
        person = "#{det} #{nom}"
      end
      form = forms.fetch(kase)
      { "format" => "pron", "lemma" => lemma.to_s, "klass" => WECHSEL.include?(lemma.to_s) ? "wechsel" : kase, "form_case" => kase,
        # no "(dieser Garten)" hint: the choices show the article and noun, and knowing the gender is part of the task (owner, 2026-12-13)
        "cases" => forms.invert, "sentence" => sentence, "person" => person, "no_hint" => true, "form" => form,
        "options" => CASES.map { |c| forms.fetch(c) }, "full" => sentence.sub("___", form), "result" => nil, "answer" => nil }
    end

    # Genitiv nouns of the templates the lexicon does not know: word in the sentence => nominative (the other cases are the nominative).
    GEN_NOM = { "Busses" => "Bus", "Briefs" => "Brief", "Zeitraums" => "Zeitraum", "Zentrums" => "Zentrum", "Erfolgs" => "Erfolg",
                "Stadtplans" => "Stadtplan", "Geburtstags" => "Geburtstag", "Abschieds" => "Abschied", "Sturms" => "Sturm", "Codes" => "Code",
                "Umweltschutzes" => "Umweltschutz" }.freeze

    # [nominative, the word as it stands, {case => form}] of the noun right after the gap, when its forms are known and the word is the
    # form of the sentence's case; nil otherwise (the card then keeps the article-only gap).
    def gap_noun(sentence, kase)
      word = sentence[/___ ([[:alpha:]-]+)/, 1] or return nil
      if kase == "gen" && (nom = GEN_NOM[word])
        return [ nom, word, CASES.to_h { |c| [ c, c == "gen" ? word : nom ] } ]
      end

      nouns = (@nouns ||= Grammar::Registry.current.inflector.lexicon.nouns.select { |n| n.gender == "m" }.group_by(&:lemma).transform_values(&:first))
      lexeme = [ word, word.delete_suffix("es"), word.delete_suffix("s"), word.delete_suffix("en"), word.delete_suffix("n") ].uniq.filter_map { |w| nouns[w] }.first
      return nil unless lexeme

      by_case = CASES.to_h { |c| [ c, noun_form(lexeme, c) ] }
      return nil unless by_case.values.all? && by_case[kase] == word

      [ lexeme.lemma, word, by_case ]
    end

    def noun_form(lexeme, kase)
      Grammar::Registry.current.inflector.noun_forms(lexeme, kase, "sg").first.first
    rescue StandardError
      nil
    end
  end
end
