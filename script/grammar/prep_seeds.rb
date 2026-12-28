# Hand-written seeds for choosing the preposition (Präpositionen) -> data/grammar/prep_seeds.yaml.
# Run: bin/rails runner script/grammar/prep_seeds.rb
# The gap is preposition + phrase: the learner writes "auf den Bus" from the chips "der" "Bus" (the preposition has no chip).
# Phrase notation: "def Bus" / "indef Termin" / "poss:mein Bruder" (inflected by the engine, its article keeps its own rule-context),
# "=nach Wörter" (fixed words, e.g. "=Hause", "=drei Jahren"), "" (da-/wo-words: the preposition is the whole gap).
# Every answer, chip and rule-context below is computed by the engine; the script fails on anything it cannot inflect.
require "yaml"

S = []
def s(kind, before, prep, phrase, after, dom, why, kase: nil, reg: "neutral", alts: [])
  S << { kind: kind, before: before, prep: prep, phrase: phrase, after: after, dom: dom, why: why, kase: kase, reg: reg, alts: alts }
end

CEFR = { "ort_wo" => "A1", "ort_wohin" => "A1", "ort_woher" => "A2", "zeit_punkt" => "A1", "zeit_dauer" => "A2", "verb_akk" => "A2", "verb_dat" => "A2", "da" => "B1", "fest_akk" => "A2", "fest_dat" => "A2", "fest_gen" => "B1" }

# ---- Wo? (place)
k = "ort_wo"
s k, "Ich bleibe heute", "zu", "=Hause", ". Ich bin krank.", "gesundheit", "Wo? zu Hause. (Wohin? nach Hause.)"
s k, "Sie ist gerade", "beim", "def Arzt", " und wartet auf das Rezept.", "gesundheit", "Wo? bei + Person: beim Arzt (bei dem Arzt).", kase: "dat"
s k, "Wir sitzen", "im", "def Café", " und trinken einen Kaffee.", "essen", "Wo? in + Dativ: im Café (in dem Café).", kase: "dat"
s k, "Mein Bruder wohnt seit zwei Jahren", "in", "=Hamburg", ".", "familie", "Wo? in + Stadt: in Hamburg. (Wohin? nach Hamburg.)"
s k, "Ich bin noch", "auf", "def Arbeit", " und komme erst um sechs nach Hause.", "arbeit_team", "Wo? auf der Arbeit (auch: bei der Arbeit).", kase: "dat", alts: [ "bei der Arbeit" ]
s k, "Wir haben uns", "auf", "def Party", " kennengelernt. Die Musik war super.", "party", "Wo? auf + Party: auf der Party.", kase: "dat"
s k, "Die Kinder spielen draußen", "im", "def Garten", ".", "familie", "Wo? in + Dativ: im Garten.", kase: "dat"
s k, "Ich übernachte heute", "bei", "poss:mein Bruder", ". Er hat ein Gästezimmer.", "familie", "Wo? bei + Person: bei meinem Bruder.", kase: "dat"
s k, "Der Schlüssel liegt", "auf", "def Tisch", ".", "wohnen", "Wo? auf + Dativ: auf dem Tisch. (Wohin? auf den Tisch.)", kase: "dat"
s k, "Treffen wir uns", "am", "def Bahnhof", "? Ich warte vor dem Eingang.", "mobilitaet", "Wo? an + Dativ: am Bahnhof.", kase: "dat"
s k, "Ich arbeite heute", "im", "=Homeoffice", ", nicht im Büro.", "arbeit_homeoffice", "Wo? „im Homeoffice“."
s k, "Er steht", "an", "def Haltestelle", " und wartet auf den Bus.", "mobilitaet", "Wo? an + Dativ: an der Haltestelle.", kase: "dat"
s k, "Das Bild hängt", "an", "def Wand", " über dem Sofa.", "wohnen", "Wo? an + Dativ: an der Wand. (Wohin? an die Wand.)", kase: "dat"
s k, "Sie studiert", "an", "def Universität", " in Köln.", "bildung", "Wo? „an der Universität“.", kase: "dat"
s k, "Wir waren gestern", "im", "def Kino", " und haben einen Film gesehen.", "freizeit", "Wo? in + Dativ: im Kino. (Wohin? ins Kino.)", kase: "dat"
s k, "Die Milch steht", "im", "def Kühlschrank", ".", "essen", "Wo? in + Dativ: im Kühlschrank.", kase: "dat"
s k, "Ich war heute Morgen", "beim", "def Bäcker", " und habe Brötchen gekauft.", "einkauf", "Wo? bei + Geschäft/Person: beim Bäcker.", kase: "dat"
s k, "Am Wochenende liegen wir", "am", "def Strand", " und schwimmen im Meer.", "urlaub", "Wo? an + Dativ: am Strand.", kase: "dat"
s k, "Im Winter fahren wir Ski. Wir machen jedes Jahr Urlaub", "in", "=der Schweiz", ".", "urlaub", "Wo? in + Land mit Artikel: in der Schweiz."
s k, "Ich habe die Jacke", "im", "=Internet", " bestellt.", "einkauf", "Wo? im Internet."

# ---- Wohin? (direction)
k = "ort_wohin"
s k, "Es ist spät, ich gehe jetzt", "nach", "=Hause", ".", "alltag", "Wohin? nach Hause. (Wo? zu Hause.)"
s k, "Mir geht es schlecht, ich muss", "zum", "def Arzt", ".", "gesundheit", "Wohin? zu + Person: zum Arzt (zu dem Arzt).", kase: "dat"
s k, "Heute Abend gehen wir", "ins", "def Kino", ". Der neue Film läuft.", "freizeit", "Wohin? in + Akkusativ: ins Kino (in das Kino).", kase: "akk"
s k, "Im Sommer fliegen wir", "nach", "=Spanien", ".", "urlaub", "Wohin? nach + Land ohne Artikel: nach Spanien."
s k, "Kommst du am Samstag mit", "auf", "def Party", "? Lena feiert Geburtstag.", "party", "Wohin? auf die Party (auch: zur Party).", kase: "akk", alts: [ "zur Party" ]
s k, "Ich fahre jeden Tag mit dem Rad", "zur", "def Arbeit", ".", "mobilitaet", "Wohin? zur Arbeit (zu der Arbeit).", kase: "dat"
s k, "Am Wochenende fahren wir", "ans", "def Meer", ", wir wollen schwimmen.", "urlaub", "Wohin? an + Akkusativ: ans Meer (an das Meer).", kase: "akk"
s k, "Leg den Schlüssel bitte", "auf", "def Tisch", ".", "wohnen", "Wohin? auf + Akkusativ: auf den Tisch. (Wo? auf dem Tisch.)", kase: "akk"
s k, "Nach der Arbeit gehe ich noch", "zum", "def Bäcker", " und kaufe Brot.", "einkauf", "Wohin? zu + Geschäft/Person: zum Bäcker.", kase: "dat"
s k, "Wir ziehen nächstes Jahr", "nach", "=Berlin", ".", "wohnen", "Wohin? nach + Stadt: nach Berlin."
s k, "Häng das Bild bitte", "an", "def Wand", ".", "wohnen", "Wohin? an + Akkusativ: an die Wand. (Wo? an der Wand.)", kase: "akk"
s k, "Ich muss noch", "zur", "def Bank", ", ich brauche Bargeld.", "arbeit_finanzen", "Wohin? zur Bank (zu der Bank).", kase: "dat"
s k, "Sie fährt im Winter zum Skifahren", "in", "=die Schweiz", ".", "urlaub", "Wohin? in + Land mit Artikel: in die Schweiz."
s k, "Stell die Milch bitte", "in", "def Kühlschrank", ".", "essen", "Wohin? in + Akkusativ: in den Kühlschrank.", kase: "akk"
s k, "Es ist so schönes Wetter, wir gehen jetzt", "in", "def Park", ".", "freizeit", "Wohin? in + Akkusativ: in den Park.", kase: "akk"
s k, "Er bringt die Kleine jeden Morgen", "in", "def Kita", ".", "familie", "Wohin? „in die Kita“ (oder „zur Kita“).", kase: "akk", alts: [ "zur Kita" ]
s k, "Fährst du heute noch", "in", "def Stadt", "? Ich brauche etwas aus der Apotheke.", "einkauf", "Wohin? in + Akkusativ: in die Stadt.", kase: "akk"
s k, "Heute Abend gehe ich", "zu", "poss:mein Freundin", ". Sie kocht für uns.", "freunde", "Wohin? zu + Person: zu meiner Freundin.", kase: "dat"
s k, "Mein Flug geht um sechs, ich fahre jetzt", "zum", "def Flughafen", ".", "reisen", "Wohin? „zum Flughafen“ („zu dem Flughafen“).", kase: "dat"
s k, "Am Sonntag fahren wir", "aufs", "def Land", " zu meinen Eltern.", "familie", "Wohin? „aufs Land“ („auf das Land“).", kase: "akk"

# ---- Woher? (origin)
k = "ort_woher"
s k, "Meine Kollegin kommt", "aus", "=Spanien", ".", "arbeit_team", "Woher? aus + Land/Stadt: aus Spanien."
s k, "Ich komme gerade", "von", "def Arbeit", " und bin total müde.", "arbeit_team", "Woher? von der Arbeit.", kase: "dat"
s k, "Er kommt gerade", "vom", "def Arzt", " und hat ein Rezept dabei.", "gesundheit", "Woher? von + Person oder Praxis: vom Arzt (von dem Arzt).", kase: "dat"
s k, "Wann kommst du", "aus", "def Urlaub", " zurück?", "urlaub", "Woher? aus dem Urlaub.", kase: "dat"
s k, "Sie holt die Kinder um vier", "von", "def Schule", " ab.", "familie", "Woher? von der Schule.", kase: "dat"
s k, "Wir kommen gerade", "aus", "def Kino", ", der Film war toll.", "freizeit", "Woher? aus + Gebäude: aus dem Kino.", kase: "dat"
s k, "Ich habe gerade eine Nachricht", "von", "poss:mein Chef", " bekommen.", "arbeit_team", "Woher? von + Person: von meinem Chef.", kase: "dat"
s k, "Er arbeitet heute", "von", "=zu Hause", ". Ins Büro fährt er nicht.", "arbeit_homeoffice", "Woher? von zu Hause."
s k, "Nimm bitte die Milch", "aus", "def Kühlschrank", ".", "essen", "Woher? aus + Dativ: aus dem Kühlschrank.", kase: "dat"
s k, "Das Paket kommt direkt", "aus", "=China", ".", "einkauf", "Woher? aus + Land: aus China."
s k, "Wir kommen gerade", "von", "def Party", ". Sie war super.", "party", "Woher? von + Veranstaltung: von der Party.", kase: "dat"
s k, "Der Zug", "aus", "=München", " hat zehn Minuten Verspätung.", "reisen", "Woher? aus + Stadt: aus München."
s k, "Sie kommt gerade", "vom", "def Bäcker", " und hat frische Brötchen.", "einkauf", "Woher? vom Bäcker (von dem Bäcker).", kase: "dat"
s k, "Ich hole dich", "vom", "def Flughafen", " ab. Wann landest du?", "reisen", "Woher? vom Flughafen.", kase: "dat"
s k, "Er hat die Bücher", "aus", "def Bibliothek", " mitgebracht.", "bildung", "Woher? aus + Gebäude: aus der Bibliothek.", kase: "dat"
s k, "Wir kommen gerade", "vom", "def Strand", ", es war total voll.", "urlaub", "Woher? vom Strand (von dem Strand).", kase: "dat"
s k, "Nimm deine Sachen bitte", "vom", "def Tisch", ", wir essen gleich.", "wohnen", "Woher? von + Dativ: vom Tisch.", kase: "dat"
s k, "Wann kommt ihr", "aus", "=der Schweiz", " zurück? Die Kinder vermissen euch.", "familie", "Woher? aus + Land mit Artikel: aus der Schweiz."

# ---- Zeitpunkt (point in time)
k = "zeit_punkt"
s k, "Der Kurs beginnt", "am", "=Montag", ".", "bildung", "Tage: am Montag."
s k, "Wir fahren", "im", "=Juli", " nach Italien.", "urlaub", "Monate: im Juli."
s k, "Der Zug fährt", "um", "=acht Uhr", " ab.", "reisen", "Uhrzeit: um acht Uhr."
s k, "Was machst du", "am", "=Wochenende", "? Hast du schon Pläne?", "freizeit", "am Wochenende."
s k, "In Köln ist es", "im", "=Winter", " oft grau.", "koeln", "Jahreszeiten: im Winter."
s k, "Wir sehen uns", "zu", "=Weihnachten", " bei meinen Eltern.", "familie", "Weihnachten: zu Weihnachten (oder an Weihnachten).", alts: [ "an Weihnachten" ]
s k, "Ich jogge immer", "am", "=Morgen", ", bevor ich arbeite.", "freizeit", "Morgen und Abend: am Morgen, am Abend (aber in der Nacht)."
s k, "Das Meeting ist", "am", "=Dienstag", " um zehn.", "arbeit_meeting", "Tage: am Dienstag."
s k, "Er hat", "im", "=Mai", " Geburtstag.", "familie", "Monate: im Mai."
s k, "Ich kann", "in", "=der Nacht", " nicht schlafen, die Nachbarn sind so laut.", "wohnen", "Am Morgen, am Abend, aber: in der Nacht."
s k, "Die Party fängt", "um", "=neun Uhr", " an.", "party", "Uhrzeit: um neun Uhr."
s k, "Wir grillen", "im", "=Sommer", " jeden Samstag.", "freizeit", "Jahreszeiten: im Sommer."
s k, "Wir essen", "am", "=Abend", " zusammen, mittags hat keiner Zeit.", "familie", "Abend: am Abend."
s k, "Die Bäckerei hat", "am", "=Sonntag", " geschlossen.", "einkauf", "Tage: am Sonntag."
s k, "Wir treffen uns", "um", "=halb acht", " vor dem Kino.", "freizeit", "Uhrzeit: um halb acht."
s k, "Ich habe", "im", "=August", " drei Wochen Urlaub.", "arbeit_team", "Monate: im August."
s k, "Wir fahren", "zu", "=Ostern", " zu meiner Oma.", "familie", "Ostern: zu Ostern (oder an Ostern, über Ostern).", alts: [ "an Ostern", "über Ostern" ]
s k, "Die Kita schließt", "am", "=Freitag", " schon um drei.", "familie", "Tage: am Freitag."
s k, "Der Laden öffnet erst", "um", "=zehn", ".", "einkauf", "Uhrzeit: um zehn."
s k, "Wir fliegen", "im", "=Herbst", " nach Portugal.", "urlaub", "Jahreszeiten: im Herbst."

# ---- Zeitraum (span: seit, vor, in, ab, bis, nach, für)
k = "zeit_dauer"
s k, "Ich wohne", "seit", "=drei Jahren", " in Köln.", "koeln", "seit: begann früher und dauert noch an."
s k, "Er ist", "vor", "=zwei Wochen", " angekommen.", "reisen", "vor: ein Zeitpunkt in der Vergangenheit."
s k, "Wartet bitte auf uns, wir sind", "in", "=zehn Minuten", " da.", "freunde", "in: ein Zeitpunkt in der Zukunft.", reg: "informal"
s k, "Die neue Regel gilt", "ab", "=Montag", ".", "arbeit_team", "ab: von diesem Zeitpunkt an."
s k, "Ich bin noch", "bis", "=Freitag", " im Urlaub.", "urlaub", "bis: das Ende eines Zeitraums."
s k, "Wir gehen", "nach", "def Essen", " noch spazieren.", "freizeit", "nach + Dativ: danach.", kase: "dat"
s k, "Wir fahren", "für", "=zwei Wochen", " nach Portugal, dann geht die Arbeit wieder los.", "urlaub", "für: eine geplante Dauer."
s k, "Ich lerne", "seit", "=einem Jahr", " Deutsch und kann schon viel sagen.", "bildung", "seit + Dativ: es dauert noch an."
s k, "Sie hat die Firma", "vor", "=einem Monat", " verlassen.", "arbeit_bewerbung", "vor + Dativ: schon vorbei."
s k, "Beeil dich, der Film fängt", "in", "=fünf Minuten", " an!", "freizeit", "in: gleich, in der Zukunft.", reg: "informal"
s k, "Ich habe ihn", "seit", "=Monaten", " nicht mehr gesehen. Wie geht es ihm?", "freunde", "seit: bis heute."
s k, "Kannst du das", "bis", "=morgen", " erledigen? Dann ist das Meeting.", "arbeit_projekt", "bis: spätestens dann."
s k, "Ich arbeite", "ab", "=nächster Woche", " im Homeoffice, vorher noch im Büro.", "arbeit_homeoffice", "ab: von dann an."
s k, "Er hat", "vor", "=drei Monaten", " gekündigt und sucht jetzt einen neuen Job.", "arbeit_bewerbung", "vor: schon vorbei."
s k, "Wir sind", "seit", "=zehn Jahren", " verheiratet.", "familie", "seit: begann früher und dauert noch an."
s k, "Ich gehe", "nach", "def Film", " sofort ins Bett, ich muss früh raus.", "freizeit", "nach + Dativ: danach.", kase: "dat"
s k, "Hab noch etwas Geduld, die Pizza ist", "in", "=zwanzig Minuten", " fertig.", "essen", "in: in der Zukunft.", reg: "informal"
s k, "Das Büro ist", "bis", "=Montag", " geschlossen. Am Dienstag sind wir wieder da.", "arbeit_buero", "bis: das Ende."

# ---- Verb + preposition with the accusative
k = "verb_akk"
s k, "Ich warte schon zwanzig Minuten", "auf", "def Bus", ".", "mobilitaet", "warten auf + Akkusativ.", kase: "akk"
s k, "Wir freuen uns schon", "auf", "def Urlaub", ". Zwei Wochen Sonne!", "urlaub", "sich freuen auf + Akkusativ: etwas kommt noch.", kase: "akk"
s k, "Denk bitte", "an", "def Termin", "! Er ist morgen um neun.", "arbeit_meeting", "denken an + Akkusativ.", kase: "akk", reg: "informal"
s k, "Er interessiert sich sehr", "für", "=Politik", " und liest jeden Tag die Zeitung.", "bildung", "sich interessieren für + Akkusativ."
s k, "Kannst du dich heute", "um", "=die Kinder", " kümmern? Ich muss länger arbeiten.", "familie", "sich kümmern um + Akkusativ.", reg: "informal"
s k, "Sie ärgert sich", "über", "poss:ihr Kollege", ". Er ist schon wieder zu spät.", "arbeit_team", "sich ärgern über + Akkusativ.", kase: "akk"
s k, "Ich bedanke mich", "für", "def Geschenk", ". Es ist wunderschön.", "party", "sich bedanken für + Akkusativ.", kase: "akk"
s k, "Wir haben lange", "über", "def Problem", " gesprochen und eine Lösung gefunden.", "arbeit_projekt", "sprechen über + Akkusativ (das Thema).", kase: "akk"
s k, "Sie bewirbt sich", "um", "def Stelle", " bei einer Bank in Köln.", "arbeit_bewerbung", "sich bewerben um + Akkusativ (auch: auf die Stelle).", kase: "akk", alts: [ "auf die Stelle" ]
s k, "Pass bitte", "auf", "def Hund", " auf, er ist noch sehr klein.", "familie", "aufpassen auf + Akkusativ.", kase: "akk", reg: "informal"
s k, "Wir müssen noch", "über", "def Angebot", " nachdenken, bevor wir entscheiden.", "arbeit_kunden", "nachdenken über + Akkusativ.", kase: "akk"
s k, "Sie bittet den Kunden", "um", "=mehr Zeit", ", weil das Projekt größer ist.", "arbeit_kunden", "bitten um + Akkusativ."
s k, "Ich erinnere mich gern", "an", "def Urlaub", " in Italien.", "urlaub", "sich erinnern an + Akkusativ.", kase: "akk"
s k, "Die Kinder freuen sich riesig", "über", "=die Geschenke", " unter dem Baum.", "familie", "sich freuen über + Akkusativ: etwas ist schon da."
s k, "Warum antwortet er nicht", "auf", "poss:mein Nachricht", "? Ich habe sie gestern geschickt.", "freunde", "antworten auf + Akkusativ.", kase: "akk", reg: "informal"
s k, "Sie macht sich Sorgen", "um", "poss:ihr Vater", ", er ist seit Tagen krank.", "familie", "sich Sorgen machen um + Akkusativ.", kase: "akk"
s k, "Wir streiten uns ständig", "über", "=Geld", ".", "familie_streit", "sich streiten über + Akkusativ."
s k, "Er hat sich", "über", "def Essen", " beschwert, es war kalt.", "essen", "sich beschweren über + Akkusativ.", kase: "akk"
s k, "Vielen Dank", "für", "def Einladung", " zur Party!", "party", "Dank für + Akkusativ.", kase: "akk"
s k, "Ich habe mich schnell", "an", "def Stadt", " gewöhnt. Jetzt finde ich Köln toll.", "koeln", "sich gewöhnen an + Akkusativ.", kase: "akk"

# ---- Verb + preposition with the dative
k = "verb_dat"
s k, "Sie träumt", "von", "indef Haus", " am Meer.", "wohnen", "träumen von + Dativ.", kase: "dat"
s k, "Nimmst du morgen", "am", "def Meeting", " teil?", "arbeit_meeting", "teilnehmen an + Dativ: am Meeting (an dem Meeting).", kase: "dat", alts: [ "an dem Meeting" ]
s k, "Mein Sohn hat Angst", "vor", "def Dunkelheit", ". Er schläft nur mit Licht.", "familie", "Angst haben vor + Dativ.", kase: "dat"
s k, "Der Kunde hat", "nach", "def Preis", " gefragt.", "arbeit_kunden", "fragen nach + Dativ.", kase: "dat"
s k, "Ob wir draußen essen, hängt", "vom", "def Wetter", " ab.", "essen", "abhängen von + Dativ: vom Wetter (von dem Wetter).", kase: "dat", alts: [ "von dem Wetter" ]
s k, "Ich muss dringend", "mit", "poss:mein Chef", " sprechen, es geht um mein Gehalt.", "arbeit_team", "sprechen mit + Dativ (die Person).", kase: "dat"
s k, "Er hat sich nicht", "von", "=den Kollegen", " verabschiedet. Das war unhöflich.", "arbeit_team", "sich verabschieden von + Dativ."
s k, "Wir sind sehr zufrieden", "mit", "def Ergebnis", ". Alles hat gut funktioniert.", "arbeit_projekt", "zufrieden sein mit + Dativ.", kase: "dat"
s k, "Sie leidet", "an", "indef Erkältung", " und bleibt heute im Bett.", "gesundheit", "leiden an + Dativ (Krankheit).", kase: "dat"
s k, "Unser Team besteht", "aus", "=fünf Leuten", ".", "arbeit_team", "bestehen aus + Dativ."
s k, "Er erzählt", "von", "poss:sein Reise", " nach Japan.", "reisen", "erzählen von + Dativ.", kase: "dat"
s k, "Ich habe gestern", "mit", "poss:mein Schwester", " telefoniert, sie kommt morgen.", "familie", "telefonieren mit + Dativ.", kase: "dat"
s k, "Er gehört", "zum", "def Team", " und kommt jeden Freitag zum Training.", "freizeit", "gehören zu + Dativ: zum Team (zu dem Team).", kase: "dat", alts: [ "zu dem Team" ]
s k, "Ich lade dich", "zu", "poss:mein Party", " ein, ich habe Geburtstag.", "party", "einladen zu + Dativ.", kase: "dat"
s k, "Kannst du mir", "beim", "def Umzug", " helfen? Die Kisten sind schwer.", "wohnen", "helfen bei + Dativ: beim Umzug (bei dem Umzug).", kase: "dat", alts: [ "bei dem Umzug" ], reg: "informal"
s k, "Sie arbeitet seit Jahren", "bei", "indef Bank", ".", "arbeit_finanzen", "arbeiten bei + Firma (Dativ).", kase: "dat"
s k, "Wir fangen gleich", "mit", "def Meeting", " an.", "arbeit_meeting", "anfangen mit + Dativ.", kase: "dat"
s k, "Ehrlich gesagt halte ich nicht viel", "von", "def Idee", ".", "arbeit_projekt", "halten von + Dativ (Meinung).", kase: "dat"
s k, "Hör endlich", "mit", "=dem Klopfen", " auf, du machst mich nervös!", "familie_streit", "aufhören mit + Dativ.", reg: "informal"
s k, "Der Arzt rät", "zu", "indef Pause", ".", "gesundheit", "raten zu + Dativ.", kase: "dat"

# ---- da- and wo-words
k = "da"
s k, "Der Urlaub kommt bald. Ich freue mich schon", "darauf", "", ".", "urlaub", "sich freuen auf etwas → darauf."
s k, "Morgen ist der Termin. Denk bitte", "daran", "", "!", "arbeit_meeting", "denken an etwas → daran.", reg: "informal"
s k, "Sag mal,", "worauf", "", " wartest du noch?", "gefuehle", "warten auf etwas? → worauf?", reg: "informal"
s k, "Das Projekt ist schwierig. Wir sprechen morgen", "darüber", "", ".", "arbeit_projekt", "sprechen über etwas → darüber."
s k, "Danke für die Hilfe! Ich bedanke mich herzlich", "dafür", "", ".", "freunde", "sich bedanken für etwas → dafür."
s k, "Die App funktioniert nicht. Kümmerst du dich", "darum", "", "?", "arbeit_it", "sich kümmern um etwas → darum.", reg: "informal"
s k, "Hast du die Mail gelesen? Was hältst du", "davon", "", "?", "arbeit_buero", "halten von etwas → davon.", reg: "informal"
s k, "Und,", "worüber", "", " habt ihr so lange gesprochen?", "freunde", "sprechen über etwas? → worüber?", reg: "informal"
s k, "Sie hat ein neues Fahrrad und fährt jeden Tag", "damit", "", " zur Arbeit.", "mobilitaet", "fahren mit etwas → damit."
s k, "Ich habe keine Lust", "dazu", "", ", heute zu kochen.", "essen", "Lust haben zu etwas → dazu."
s k, "Sag mal,", "worüber", "", " hat sich der Chef so geärgert?", "arbeit_team", "sich ärgern über etwas? → worüber?", reg: "informal"
s k, "Ob wir grillen? Das hängt", "davon", "", " ab, wie das Wetter wird.", "freizeit", "abhängen von etwas → davon."
s k, "Mein Handy ist kaputt, dabei habe ich mich so", "daran", "", " gewöhnt.", "alltag", "sich gewöhnen an etwas → daran."
s k, "Weißt du,", "wovon", "", " sie träumt? Von einem Haus am Meer.", "gefuehle", "träumen von etwas? → wovon?"
s k, "Das ist eine gute Idee. Ich bin", "dafür", "", ".", "arbeit_projekt", "für etwas sein → dafür."
s k, "Wir haben einen Fehler gemacht. Wir müssen", "darüber", "", " reden.", "arbeit_team", "reden über etwas → darüber."
s k, "Sag mal,", "wofür", "", " interessierst du dich eigentlich?", "freunde", "sich interessieren für etwas? → wofür?", reg: "informal"
s k, "Der Kurs war super. Ich erinnere mich gern", "daran", "", ".", "bildung", "sich erinnern an etwas → daran."

# ---- added 2026-12-20, appended at the end so the earlier seed ids stay the same
k = "ort_wo"
# auf + surface and islands (owner, 2026-12-20: "yes add topics not yet seen in the app"): the sentence makes "auf" the only fit
s k, "Die Katze liegt den ganzen Tag", "auf", "def Dach", " in der Sonne, ganz oben über der Straße.", "wohnen", "", kase: "dat"
s k, "Wir frühstücken im Sommer", "auf", "def Balkon", " und sehen auf den Park.", "wohnen", "", kase: "dat"
s k, "Dein Handy liegt", "auf", "def Schreibtisch", ", direkt neben der Tastatur.", "wohnen", "", kase: "dat"
s k, "Nach dem Essen schläft Opa immer kurz", "auf", "def Sofa", " im Wohnzimmer.", "familie", "", kase: "dat"
s k, "Die Kinder sitzen", "auf", "def Boden", " und spielen mit den Autos.", "familie", "", kase: "dat"
s k, "Die Nummer steht", "auf", "def Zettel", " an der Kühlschranktür.", "wohnen", "", kase: "dat"
s k, "Der Kuchen steht schon", "auf", "def Teller", ", nimm dir ein Stück.", "essen", "", kase: "dat"
s k, "Wir machen ein Picknick", "auf", "def Wiese", " hinter dem See.", "freizeit", "", kase: "dat"
s k, "Am Sonntag waren wir", "auf", "def Berg", " und hatten eine tolle Aussicht.", "freizeit", "", kase: "dat"
s k, "Er wartet", "auf", "def Brücke", " über dem Rhein auf uns.", "mobilitaet", "", kase: "dat"
s k, "Meine Eltern haben ein Ferienhaus", "auf", "=Mallorca", ". Wir fahren jeden Sommer hin.", "urlaub", ""
s k, "Die Familie lebt seit Jahren", "auf", "def Insel", " Sylt und liebt das Meer.", "urlaub", "", kase: "dat"
s k, "Im Urlaub waren wir", "auf", "=Kreta", " und haben viel gebadet.", "urlaub", ""
s k, "Auf der Fähre sind alle müde. Bald sind wir", "auf", "def Insel", ".", "urlaub", "", kase: "dat"
k = "ort_wohin"
# auf + surface and islands (owner, 2026-12-20)
s k, "Stell die Vase bitte", "auf", "def Tisch", ", mitten zwischen die Teller.", "wohnen", "", kase: "akk"
s k, "Der Techniker klettert", "auf", "def Dach", ", um die Antenne zu reparieren.", "wohnen", "", kase: "akk"
s k, "Leg deine Jacke nicht", "auf", "def Boden", ", häng sie an die Garderobe!", "familie", "", kase: "akk"
s k, "Ich bin so müde, ich lege mich kurz", "auf", "def Sofa", ".", "familie", "", kase: "akk"
s k, "Er setzt sich", "auf", "def Stuhl", " am Fenster und liest.", "wohnen", "", kase: "akk"
s k, "Schreib deine Nummer", "auf", "def Zettel", ", dann rufe ich dich an.", "arbeit_team", "", kase: "akk"
s k, "Die Kinder rennen", "auf", "def Spielplatz", " und schaukeln.", "familie", "", kase: "akk"
s k, "Wir steigen morgen", "auf", "def Berg", " und machen oben ein Foto.", "freizeit", "", kase: "akk"
s k, "Stell die Blumen", "auf", "def Balkon", ", da haben sie mehr Sonne.", "wohnen", "", kase: "akk"
s k, "Im Sommer fliegen wir", "auf", "=Mallorca", " und mieten ein Ferienhaus.", "urlaub", ""
s k, "Mit der Fähre fahren wir", "auf", "def Insel", " Rügen.", "urlaub", "", kase: "akk"
s k, "Nächstes Jahr reisen wir", "auf", "=Kreta", ", weil es dort im Mai schon warm ist.", "urlaub", ""
s k, "Leg die Bücher bitte", "auf", "def Regal", " über dem Schreibtisch.", "bildung", "", kase: "akk"
s k, "Er schreibt die Einkaufsliste", "auf", "def Zettel", " und geht los.", "einkauf", "", kase: "akk"
# prepositions with a fixed case (owner, 2026-12-20: (A) "yes"); appended, so the ids above stay
k = "fest_akk"
s k, "Jeden Morgen laufe ich", "durch", "def Park", " zur Arbeit.", "freizeit", "", kase: "akk"
s k, "Ich trinke meinen Kaffee immer", "ohne", "indef Zucker", ".", "essen", "", kase: "akk"
s k, "Das Auto ist", "gegen", "indef Baum", " gefahren.", "mobilitaet", "", kase: "akk"
s k, "Die Kinder sitzen", "um", "def Tisch", " und warten auf das Essen.", "familie", "", kase: "akk"
k = "fest_dat"
s k, "Die Apotheke ist direkt", "gegenüber", "def Bahnhof", ".", "einkauf", "", kase: "dat"
s k, "Alle waren da", "außer", "def Chef", ".", "arbeit_team", "", kase: "dat"
s k, "Ich fahre jeden Tag", "mit", "def Bus", " ins Büro.", "mobilitaet", "", kase: "dat"
s k, "Sie kommt gerade", "aus", "def Supermarkt", ".", "einkauf", "", kase: "dat"
k = "fest_gen"
s k, "Das Spiel fällt", "wegen", "def Regen", " aus.", "freizeit", "", kase: "gen", alts: [ "aufgrund des Regens" ]
s k, "Wir wandern", "trotz", "def Kälte", " auf den Berg.", "freizeit", "", kase: "gen"
s k, "Bitte schalte das Handy", "während", "def Besprechung", " aus.", "arbeit_team", "", kase: "gen"
s k, "Ich nehme heute", "statt", "def Auto", " das Fahrrad.", "mobilitaet", "", kase: "gen", alts: [ "anstatt des Autos" ]


A1_Q = { "ort_wo" => "Wo?", "ort_wohin" => "Wohin?", "zeit_punkt" => "Wann?" }
reg = Grammar::Registry.current
inf = reg.inflector
tax = reg.taxonomy
lines = [ "version: 1", "sentences:" ]
out = S.each_with_index.map do |x, i|
  kase = x[:kase] || { "verb_akk" => "akk", "verb_dat" => "dat" }[x[:kind]]
  gap = { "type" => "prep", "kind" => x[:kind], "prep" => x[:prep], "case" => kase.to_s }
  phrase = x[:phrase]
  if phrase.start_with?("=")
    gap["rest"] = phrase[1..].split
  elsif !phrase.empty?
    det, noun = phrase.split(" ", 2)
    dtype, dlemma = det.split(":")
    d = { "type" => dtype }
    d["lemma"] = dlemma if dlemma
    gap["np"] = { "number" => "sg", "det" => d, "adj" => [], "noun" => noun }
  end
  base_answer = gap["np"] || gap["rest"] ? nil : x[:prep]
  first = Grammar::Registry.current.inflector.inflect(gap, trap: false).variants.first
  alts = (x[:alts] + Content::PrepEquivalents.alternatives(x[:kind], first, sentence: "#{x[:before]} #{x[:after]}")).uniq - [ first ]
  gap["alts"] = alts unless alts.empty?
  infl = inf.inflect(gap, trap: false)
  codes = infl.facets.map { |f| tax.classify!(f) }.uniq
  primary = tax.classify!(infl.facets.first)
  id = format("praep.%03d", i + 1)
  cefr = codes.map { |c| tax.rc(c).cefr }.push(CEFR.fetch(x[:kind])).max_by { |l| Grammar::Data::CEFR.index(l) }
  # A1 texts may only use the A1 word list (grammar:check AC-30): the question and the answer, the answer quoted
  # A1 texts may only use the A1 word list (grammar:check AC-30); the example after the colon is quoted, so its nouns are exempt
  why = if x[:kind].start_with?("ort_") then Content::PrepWhy.place(x[:kind], infl.variants.first) # what the preposition means for places
        elsif x[:kind].start_with?("fest_") then Content::Corpus::PrepImporter.fixed_why(x[:kind], infl.variants.first)
        else x[:why]
        end
  if cefr == "A1" && why.include?(":") && !x[:kind].start_with?("ort_")
    head, tail = why.split(":", 2)
    why = "#{head}: „#{tail.strip.delete("„“").sub(/\.\z/, "")}“."
  end
  {
    "id" => id, "sentence" => "#{x[:before]} ___#{x[:after]}", "gap" => gap, "answers" => infl.variants, "chips" => infl.chips,
    "rc" => codes, "primary" => primary,
    "trigger" => { "kind" => "construction", "id" => "praep_#{x[:kind]}", "text_de" => why },
    "number_forced_by" => { "kind" => "fixed" }, "cefr" => cefr, "domain" => x[:dom], "register" => x[:reg], "frame" => id, "lemmas" => []
  }
end
File.write(Rails.root.join("data/grammar/prep_seeds.yaml"), { "version" => 1, "sentences" => out }.to_yaml(line_width: -1))
puts "prep seeds #{out.size}"
out.group_by { |o| o["primary"] }.each { |k, v| puts "  #{k}: #{v.size}" }
