"""Case-government rule cards (kind: government). Appended to the cards of rulecards_src.py by build_rulecards.py.

These cards answer "Warum dieser Kasus?": the verb or preposition decides the case. Every verb and preposition named in a list below is
generated from (and checked against) data/grammar/lexicon.yaml, so a list can never name a word with the wrong government."""
import os, yaml
import miniinfl as m
import rulecards_src as rs
V, P = rs.V, rs.P

LEX = m.LEX
VERB = {v["id"]: v for v in LEX["verbs"]}
PREP = {p["id"]: p for p in LEX["prepositions"]}

def lemmas(ids, kind="verb"):
    """'helfen, danken' - ids are checked against the lexicon; reflexive ids print as 'sich freuen'."""
    out = []
    for i in ids:
        assert (VERB if kind == "verb" else PREP).get(i), f"not in lexicon: {kind} {i}"
        out.append(i.replace("_", " "))
    return ", ".join(out)

def check_gov(ids, case, kind="verb"):
    table = VERB if kind == "verb" else PREP
    for i in ids:
        assert i in table, f"not in lexicon: {kind} {i}"
        entry = table[i]
        gov = [g["case"] for g in entry["governs"]] if kind == "verb" else entry["governs"]
        assert case in gov, f"{kind} {i} does not govern {case}: {gov}"
    return ids

CASE_DE = dict(nom="Nominativ", akk="Akkusativ", dat="Dativ", gen="Genitiv")

def gov_patterns(rules, extra_wc=("art", "pron")):
    """rules: {(expected_case, given_case): (note_de, cause_de)} -> one pattern per word class."""
    out = []
    for wc in extra_wc:
        for (exp, giv), (note, cause) in rules.items():
            out.append(P(f"{giv}_for_{exp}_{wc}", dict(word_class=wc, case=exp), dict(word_class=wc, case=giv), note, cause))
    return out

GCARDS = []
def gcard(id, title, variants, patterns, lex=None, see_also=None):
    GCARDS.append(dict(id=id, covers=[], kind="government", title_de=title, variants=variants, error_patterns=patterns,
                       lex=lex or {}, see_also=see_also or []))

# Verb lists, all from the lexicon ------------------------------------------------------------------------------------------------
AKK_A1 = check_gov(["haben", "brauchen", "kaufen", "sehen", "suchen", "finden", "nehmen"], "akk")
AKK_A2 = check_gov(["besuchen", "einladen", "anrufen", "informieren", "planen", "ausfüllen"], "akk")
AKK_B1 = check_gov(["bearbeiten", "prüfen", "erstellen", "vorbereiten", "unterschreiben", "entwickeln", "erledigen", "vergleichen", "lösen", "organisieren", "leiten", "nutzen", "überzeugen", "begleiten"], "akk")
AKK_B2 = check_gov(["vermeiden", "beantragen", "verlängern", "bewerten", "schützen"], "akk")
AKK_ALL = [v["id"] for v in LEX["verbs"] if [g["case"] for g in v["governs"]] == ["akk"] and not v["id"].startswith("sich_")]
REFL_AKK = check_gov(["sich_freuen", "sich_beeilen", "sich_entscheiden", "sich_ärgern", "sich_treffen", "sich_kümmern", "sich_anmelden"], "akk")
DAT_A1 = check_gov(["helfen"], "dat")
DAT_A2 = check_gov(["danken", "gehören", "gefallen", "antworten", "folgen", "gratulieren", "zuhören", "passen", "schmecken", "fehlen"], "dat")
DAT_B1 = check_gov(["glauben", "vertrauen", "begegnen", "zustimmen", "raten", "absagen"], "dat")
DAT_B2 = check_gov(["widersprechen", "nützen", "schaden", "gelingen", "auffallen", "entsprechen"], "dat")
DAT_C1 = check_gov(["imponieren"], "dat")
DAT_ALL = [v["id"] for v in LEX["verbs"] if [g["case"] for g in v["governs"]] == ["dat"]]
DA_A1 = check_gov(["geben", "schicken", "zeigen", "schenken", "bringen"], "dat")
DA_A2 = check_gov(["erklären", "anbieten", "erzählen", "verkaufen", "schreiben"], "dat")
DA_B1 = check_gov(["empfehlen", "mitteilen", "leihen", "liefern", "vorschlagen", "versprechen", "überweisen", "erlauben"], "dat")
DA_B2 = check_gov(["verbieten"], "dat")
DA_ALL = [v["id"] for v in LEX["verbs"] if [g["case"] for g in v["governs"]][:2] == ["dat", "akk"] and not v["id"].startswith("sich_")]
REFL_DAT = check_gov(["sich_merken", "sich_leisten", "sich_gönnen", "sich_notieren", "sich_überlegen", "sich_ansehen", "sich_vorstellen", "sich_wünschen", "sich_kaufen"], "dat")
GEN_V = check_gov(["gedenken", "bedürfen", "sich_bedienen", "sich_vergewissern", "sich_enthalten", "sich_erfreuen"], "gen")
GEN_V2 = check_gov(["beschuldigen", "anklagen", "verdächtigen"], "gen")
FEST = ["sich_freuen", "sich_ärgern", "sich_kümmern", "sich_bewerben", "sich_vorbereiten", "sich_entscheiden", "sich_beschweren", "sich_treffen", "sich_anmelden"]
lemmas(FEST)
PAKK = check_gov(["durch", "für", "gegen", "ohne", "um", "bis", "entlang"], "akk", "prep")
PDAT = check_gov(["aus", "außer", "bei", "mit", "nach", "seit", "von", "zu", "gegenüber", "ab"], "dat", "prep")
PDAT_C1 = check_gov(["entgegen", "gemäß"], "dat", "prep")
PGEN_B1 = check_gov(["wegen", "trotz", "während", "statt"], "gen", "prep")
PGEN_B2 = check_gov(["aufgrund", "innerhalb", "außerhalb"], "gen", "prep")
PGEN_C1 = check_gov(["angesichts", "anlässlich", "infolge", "mittels", "mithilfe", "binnen", "zugunsten", "hinsichtlich", "bezüglich"], "gen", "prep")
WECHSEL = [p["id"] for p in LEX["prepositions"] if p.get("two_way")]
assert WECHSEL == ["an", "auf", "hinter", "in", "neben", "über", "unter", "vor", "zwischen"], WECHSEL
def pl(ids): return ", ".join(ids)

# ======================================================================= GOV.ERKENNEN
gcard("GOV.ERKENNEN", "Kasus erkennen: Subjekt, Objekt, Prädikativ", [
 V("A1", "Das Verb ist wichtig. Frage: Wer oder was macht etwas? Das ist das Subjekt. Es steht im Nominativ. Frage: Wen oder was? Das ist das Objekt. Es steht im Akkusativ. Nach „sein“ steht auch der Nominativ.",
   "Fehler: Ich sehe der Mann. Richtig: Ich sehe den Mann. (Wen sehe ich? Das ist das Objekt.)",
   "Das Verb ist wichtig. Dann: Wer? Wen? Wem?",
   table=[["Frage", "Kasus", "Beispiel"],
          ["Wer oder was macht etwas?", "Nominativ (Subjekt)", "**Der Mann** liest."],
          ["Wen oder was?", "Akkusativ (Objekt)", "Ich sehe **den Mann**."],
          ["Wem?", "Dativ (Objekt)", "Ich helfe **dem Mann**."],
          ["Nach „sein“", "Nominativ", "Das ist **der Mann**."]]),
 V("A2", "Das Verb entscheidet über den Kasus. So gehst du vor: 1. Such das Verb. 2. Wer oder was macht etwas? Das ist das Subjekt (Nominativ). 3. Braucht das Verb noch ein Objekt? Dann gilt: „Wen oder was?“ ist der Akkusativ, „Wem?“ ist der Dativ. Nach „sein“, „werden“ und „bleiben“ steht kein Objekt, sondern ein Prädikativ. Es steht im Nominativ, wie das Subjekt.",
   "Fehler: Er ist einen guten Chef. Richtig: Er ist ein guter Chef. (Nach „sein“ steht der Nominativ.)",
   "sein, werden, bleiben: zweimal Nominativ.",
   table=[["Satzteil", "Frage", "Kasus", "Beispiel"],
          ["Subjekt", "Wer oder was?", "Nominativ", "**Die Chefin** liest den Bericht."],
          ["Akkusativobjekt", "Wen oder was?", "Akkusativ", "Die Chefin liest **den Bericht**."],
          ["Dativobjekt", "Wem?", "Dativ", "Die Chefin hilft **dem Kollegen**."],
          ["Prädikativ", "Nach sein, werden, bleiben", "Nominativ", "Sie wird **eine gute Chefin**."]]),
 V("B1", "Prädikativ und Objekt sehen oft gleich aus, aber sie haben einen anderen Kasus. Nach „sein“, „werden“ und „bleiben“ sagt das zweite Nomen, was das Subjekt ist. Dann steht es im Nominativ. Bei den meisten anderen Verben ist das zweite Nomen ein Objekt. Das Genitivattribut gehört zu einem Nomen und antwortet auf „Wessen?“. Es steht im Genitiv.",
   "Fehler: Das ist einen Fehler. Richtig: Das ist ein Fehler. (Aber: Ich mache einen Fehler. Hier ist „einen Fehler“ das Objekt.)",
   "sein = gleich (Nominativ). Andere Verben = Objekt (meist Akkusativ).",
   table=[["Satz", "Kasus", "Warum?"],
          ["Das ist **ein Fehler**.", "Nominativ", "Prädikativ nach „sein“"],
          ["Ich mache **einen Fehler**.", "Akkusativ", "Objekt von „machen“ (Wen oder was?)"],
          ["Er bleibt **der Chef** des Teams.", "Nominativ", "Prädikativ nach „bleiben“"],
          ["Das Büro **meines Chefs** ist groß.", "Genitiv", "Genitivattribut (Wessen Büro?)"]]),
 V("B2", "Das Relativpronomen richtet sich in Genus und Numerus nach dem Bezugswort. Den Kasus bestimmt seine Rolle im Relativsatz: Ist es Subjekt, steht der Nominativ. Ist es Objekt, entscheidet das Verb im Relativsatz zwischen Akkusativ und Dativ. Auch Demonstrativ- und Possessivpronomen übernehmen den Kasus der Rolle, die sie im Satz haben.",
   "Fehler: Der Kunde, dem ich anrufe, ... Richtig: Der Kunde, den ich anrufe, ... („anrufen“ verlangt den Akkusativ.)",
   "Relativsatz: Genus vom Bezugswort, Kasus vom Verb im Relativsatz.",
   table=[["Relativsatz", "Kasus", "Warum?"],
          ["Der Kunde, **der** anruft, ...", "Nominativ", "Subjekt von „anrufen“"],
          ["Der Kunde, **den** ich anrufe, ...", "Akkusativ", "Objekt von „anrufen“"],
          ["Der Kunde, **dem** ich helfe, ...", "Dativ", "„helfen“ verlangt den Dativ"],
          ["Der Kunde, **dessen** Vertrag endet, ...", "Genitiv", "gehört zu „Vertrag“ (Wessen?)"]]),
], gov_patterns({
 ("nom", "akk"): ("„{given}“ ist {case_given_de}. {trigger_de} Hier ist es das Subjekt (oder es steht nach „sein“). Dann braucht man den Nominativ: „{expected}“.", "Akkusativ statt Nominativ"),
 ("nom", "dat"): ("„{given}“ ist {case_given_de}. {trigger_de} Hier braucht man den Nominativ: „{expected}“.", "Dativ statt Nominativ"),
 ("nom", "gen"): ("„{given}“ ist {case_given_de}. {trigger_de} Hier braucht man den Nominativ: „{expected}“.", "Genitiv statt Nominativ"),
 ("akk", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Hier ist es das Objekt: Wen oder was? Das ist der Akkusativ: „{expected}“.", "Nominativ statt Akkusativ"),
 ("akk", "dat"): ("„{given}“ ist {case_given_de}. {trigger_de} Hier ist es das Objekt: Wen oder was? Das ist der Akkusativ: „{expected}“.", "Dativ statt Akkusativ"),
 ("dat", "akk"): ("„{given}“ ist {case_given_de}. {trigger_de} Hier ist die Frage: Wem? Das ist der Dativ: „{expected}“.", "Akkusativ statt Dativ"),
 ("gen", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Hier braucht man den Genitiv: „{expected}“.", "Nominativ statt Genitiv"),
 ("gen", "dat"): ("„{given}“ ist {case_given_de}. {trigger_de} Hier braucht man den Genitiv: „{expected}“.", "Dativ statt Genitiv"),
}), see_also=["GOV.VERB.AKK", "GOV.VERB.DAT"])

# ======================================================================= GOV.VERB.AKK
gcard("GOV.VERB.AKK", "Verben mit Akkusativ", [
 V("A1", f"Viele Verben haben ein Objekt im Akkusativ. Frage: Wen oder was? Zum Beispiel: {lemmas(AKK_A1)}. Nur maskulin ändert sich: der wird den, ein wird einen.",
   "Fehler: Ich suche der Schlüssel. Richtig: Ich suche den Schlüssel.",
   "Wen? Was? Nur maskulin: den, einen.",
   table=[["Verb", "Beispiel"],
          ["haben", "Ich habe **einen Termin**."],
          ["brauchen", "Wir brauchen **einen Tisch**."],
          ["kaufen", "Sie kauft **das Brot**."],
          ["sehen", "Ich sehe **den Chef**."],
          ["suchen", "Er sucht **die Tasche**."]]),
 V("A2", f"Diese Verben haben ein Objekt im Akkusativ (Wen oder was?). Auch bei Personen: {lemmas(AKK_A2)}. Bei diesen Verben steht die Person direkt im Akkusativ, ohne Präposition. Auch nach „es gibt“ steht der Akkusativ.",
   "Fehler: Ich rufe dem Kunden an. Richtig: Ich rufe den Kunden an. („anrufen“ hat ein Akkusativobjekt.)",
   "anrufen, besuchen, einladen, fragen: die Person im Akkusativ, nicht im Dativ.",
   table=[["Verb", "Beispiel"],
          ["besuchen", "Wir besuchen **den Kunden** am Montag."],
          ["einladen", "Sie lädt **ihren Kollegen** ein."],
          ["anrufen", "Ich rufe **die Ärztin** an."],
          ["informieren", "Wir informieren **das Team** heute."],
          ["es gibt", "Im Büro gibt es **einen Drucker**."]]),
 V("B1", f"Auch viele Verben der Arbeit haben ein Akkusativobjekt: {lemmas(AKK_B1)}. Reflexive Verben wie {lemmas(REFL_AKK[:4])} haben das Reflexivpronomen im Akkusativ: mich, dich, sich, uns, euch. Mit einer festen Präposition steht danach der Kasus, den die Präposition verlangt (siehe „Verben mit Präposition“).",
   "Fehler: Wir erstellen dem Bericht bis Freitag. Richtig: Wir erstellen den Bericht bis Freitag.",
   "Bei „Wen oder was?“ im Satz: Akkusativ.",
   examples=["Die Abteilung bearbeitet **die Anfrage** noch heute.", "Sie überzeugt **den Kunden** mit guten Zahlen.", "Ich freue **mich** auf das Wochenende."]),
 V("B2", f"Achtung bei Paaren: Manche Verben mit ähnlicher Bedeutung haben einen anderen Kasus. Akkusativ: {lemmas(AKK_B2)}. Dativ dagegen: „helfen“, „antworten“, „begegnen“. Vergleiche: Ich unterstütze **den Kollegen** (Akkusativ), aber ich helfe **dem Kollegen** (Dativ). Ich frage **den Chef** (Akkusativ), aber ich antworte **dem Chef** (Dativ). Die Verben muss man lernen: Der Kasus hängt vom Verb ab, nicht von der Bedeutung.",
   "Fehler: Wir unterstützen dem Team. Richtig: Wir unterstützen das Team. (Aber: Wir helfen dem Team.)",
   "Bedeutung ähnlich, Kasus anders: unterstützen + Akkusativ, helfen + Dativ.",
   table=[["Akkusativ", "Dativ"],
          ["Ich unterstütze **den Kollegen**.", "Ich helfe **dem Kollegen**."],
          ["Ich frage **den Chef**.", "Ich antworte **dem Chef**."],
          ["Ich besuche **den Kunden**.", "Ich begegne **dem Kunden**."]]),
], gov_patterns({
 ("akk", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Dieses Verb hat ein Objekt: Wen oder was? Das ist der Akkusativ: „{expected}“.", "Nominativ statt Akkusativ"),
 ("akk", "dat"): ("„{given}“ ist {case_given_de}. {trigger_de} Dieses Verb braucht den Akkusativ, nicht den Dativ: „{expected}“.", "Dativ statt Akkusativ"),
 ("akk", "gen"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Genitiv statt Akkusativ"),
}), lex=dict(case="akk", verbs=AKK_ALL + REFL_AKK), see_also=["GOV.VERB.FEST", "GOV.VERB.DAT"])

# ======================================================================= GOV.VERB.DAT
gcard("GOV.VERB.DAT", "Verben mit Dativ", [
 V("A1", "Einige Verben brauchen den Dativ. Frage: Wem? Ein Beispiel ist „helfen“. Wem helfe ich? Der Person: Ich helfe dem Mann. Ich helfe der Frau. Ich helfe den Kindern.",
   "Fehler: Ich helfe den Mann. Richtig: Ich helfe dem Mann.",
   "Wem helfe ich? helfen + Dativ.",
   table=[["", "Nominativ", "Dativ"],
          ["maskulin", "der Mann", "dem Mann"],
          ["feminin", "die Frau", "der Frau"],
          ["neutral", "das Kind", "dem Kind"],
          ["Plural", "die Kinder", "den Kindern"]]),
 V("A2", f"Diese Verben haben kein Akkusativobjekt, sondern ein Dativobjekt (Wem?): {lemmas(DAT_A1 + DAT_A2)}. Bei „gefallen“, „schmecken“, „passen“ und „fehlen“ ist das Subjekt die Sache, und der Dativ ist die Person.",
   "Fehler: Ich danke den Chef. Richtig: Ich danke dem Chef.",
   "helfen, danken, gehören, gefallen: Wem? Dativ.",
   table=[["Verb", "Beispiel"],
          ["helfen", "Ich helfe **dem Kollegen**."],
          ["danken", "Wir danken **dem Team** für die Hilfe."],
          ["gehören", "Das Handy gehört **meiner Kollegin**."],
          ["gefallen", "Die Wohnung gefällt **meinem Mann**."],
          ["antworten", "Ich antworte **dem Kunden** heute."],
          ["folgen", "Das Kind folgt **der Mutter**."],
          ["gratulieren", "Wir gratulieren **dem Kollegen** zum Geburtstag."],
          ["zuhören", "Ich höre **der Lehrerin** zu."],
          ["passen", "Der Termin passt **dem Chef**."],
          ["schmecken", "Die Suppe schmeckt **den Kindern**."],
          ["fehlen", "**Dem Team** fehlt ein Plan."]]),
 V("B1", f"Auch diese Verben haben den Dativ: {lemmas(DAT_B1)}. Bei „glauben“ steht die Person im Dativ („Ich glaube dir“), eine Sache im Akkusativ („Ich glaube das nicht“). Bei „raten“ und „absagen“ steht die Person im Dativ. Merke: „anrufen“, „besuchen“, „fragen“ und „begleiten“ haben dagegen den Akkusativ.",
   "Fehler: Wir stimmen den Vorschlag zu. Richtig: Wir stimmen dem Vorschlag zu.",
   "Person betroffen, kein „Wen?“: Dativ.",
   examples=["Wir vertrauen **dem Anbieter**.", "Sie stimmt **dem Vorschlag** zu.", "Ich glaube **dem Kollegen**.", "Wir begegnen **dem Chef** im Flur."]),
 V("B2", f"Weitere Verben mit Dativ: {lemmas(DAT_B2)}. Sie stehen oft in Texten über Arbeit und Gesellschaft. Das Subjekt ist meistens eine Sache, die Person oder Sache im Dativ ist betroffen.",
   "Fehler: Das Angebot entspricht die Wünsche des Kunden. Richtig: Das Angebot entspricht den Wünschen des Kunden.",
   "Dativverben: ein Satz ohne „Wen?“, aber mit „Wem?“.",
   examples=["Er widerspricht **dem Chef** nur selten.", "Das Training nützt **dem Team**.", "Rauchen schadet **der Gesundheit**.", "Der Fehler fällt **dem Kollegen** sofort auf.", "**Dem Team** gelingt der Test.", "Das Angebot entspricht **den Wünschen** des Kunden."]),
 V("C1", f"Auch gehobene Verben können den Dativ verlangen, zum Beispiel {lemmas(DAT_C1)}. Der Dativ bezeichnet hier die Person, auf die etwas Eindruck macht.",
   "Fehler: Das Ergebnis imponiert den Vorstand. Richtig: Das Ergebnis imponiert dem Vorstand.",
   "Neues Verb? Im Wörterbuch auf „jmdm.“ (jemandem) achten.",
   examples=["Das Ergebnis imponiert **dem Vorstand**.", "Die Präsentation imponiert **den Investoren**."]),
], gov_patterns({
 ("dat", "akk"): ("„{given}“ ist {case_given_de}. {trigger_de} Frage: Wem? Richtig ist: „{expected}“.", "Akkusativ statt Dativ"),
 ("dat", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Nominativ statt Dativ"),
 ("dat", "gen"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Genitiv statt Dativ"),
}), lex=dict(case="dat", verbs=DAT_ALL), see_also=["GOV.VERB.DATAKK", "GOV.VERB.AKK"])

# ======================================================================= GOV.VERB.DATAKK
gcard("GOV.VERB.DATAKK", "Verben mit Dativ und Akkusativ", [
 V("A1", f"Einige Verben haben zwei Objekte. Die Person steht im Dativ (Wem?). Etwas steht im Akkusativ (Was?). Zum Beispiel: {lemmas(DA_A1)}.",
   "Fehler: Ich gebe den Mann ein Buch. Richtig: Ich gebe dem Mann ein Buch.",
   "Wem? Dativ. Was? Akkusativ.",
   table=[["Verb", "Wem? (Dativ)", "Was? (Akkusativ)"],
          ["geben", "Ich gebe **dem Mann**", "ein Buch."],
          ["zeigen", "Sie zeigt **dem Kind**", "das Bild."]]),
 V("A2", f"Bei diesen Verben steht die Person im Dativ (Wem?) und die Sache im Akkusativ (Was?). Mehr Verben: {lemmas(DA_A2)}. Mit Namen oder Nomen steht meistens zuerst der Dativ, dann der Akkusativ. Mit Pronomen steht der Akkusativ zuerst: Ich gebe es ihm.",
   "Fehler: Wir erklären den Kunden das Produkt. Richtig: Wir erklären dem Kunden das Produkt.",
   "Person = Dativ, Sache = Akkusativ.",
   table=[["Verb", "Beispiel"],
          ["erklären", "Ich erkläre **dem Kunden** **den Preis**."],
          ["anbieten", "Wir bieten **der Kundin** **einen Rabatt** an."],
          ["erzählen", "Er erzählt **den Kindern** **eine Geschichte**."],
          ["verkaufen", "Sie verkauft **dem Nachbarn** **das Auto**."],
          ["schreiben", "Ich schreibe **dem Chef** **eine E-Mail**."]]),
 V("B1", f"Weitere Verben mit Dativ (Person) und Akkusativ (Sache): {lemmas(DA_B1)}. Bei „erlauben“ steht die Person im Dativ: Wir erlauben **den Mitarbeitern** **das Homeoffice**. Auch Reflexivpronomen können im Dativ stehen, wenn es schon ein Akkusativobjekt gibt: {lemmas(REFL_DAT[:5])}. Beispiel: Ich kaufe **mir** **einen Laptop**. Ohne Akkusativobjekt steht das Pronomen im Akkusativ: Ich freue **mich**.",
   "Fehler: Ich merke mich die Nummer. Richtig: Ich merke mir die Nummer. (Es gibt schon ein Akkusativobjekt: die Nummer.)",
   "Schon ein Akkusativobjekt da? Dann ist „sich“ im Dativ: mir, dir, sich.",
   examples=["Wir schicken **dem Kunden** **das Angebot**.", "Sie empfiehlt **der Kollegin** **einen Kurs**.", "Ich merke **mir** **den Termin**."]),
 V("B2", f"Auch „{lemmas(DA_B2)}“ hat zwei Objekte: Die Person steht im Dativ, die Sache im Akkusativ. Bei den Verben mit „Dativ und Akkusativ“ kann das Passiv eine Rolle spielen: Aus dem Akkusativobjekt wird das Subjekt (Nominativ), der Dativ bleibt. Aktiv: Man schickt **dem Kunden** **das Angebot**. Passiv: **Das Angebot** wird **dem Kunden** geschickt.",
   "Fehler: Der Chef verbietet die Mitarbeiter private Anrufe. Richtig: Der Chef verbietet den Mitarbeitern private Anrufe. (Person: Dativ. Sache: Akkusativ.)",
   "Dativ bleibt Dativ, auch im Passiv.",
   examples=["Der Chef verbietet **den Mitarbeitern** **private Anrufe**.", "**Das Angebot** wird **dem Kunden** geschickt."]),
], gov_patterns({
 ("dat", "akk"): ("„{given}“ ist {case_given_de}. {trigger_de} Das ist die Person. Frage: Wem? Das ist der Dativ: „{expected}“.", "Akkusativ statt Dativ"),
 ("dat", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Das ist die Person. Frage: Wem? Das ist der Dativ: „{expected}“.", "Nominativ statt Dativ"),
 ("akk", "dat"): ("„{given}“ ist {case_given_de}. {trigger_de} Das ist etwas: Was? Das ist der Akkusativ: „{expected}“.", "Dativ statt Akkusativ"),
 ("akk", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Das ist etwas: Was? Das ist der Akkusativ: „{expected}“.", "Nominativ statt Akkusativ"),
}), lex=dict(case="dat", verbs=DA_ALL + REFL_DAT), see_also=["GOV.VERB.DAT", "GOV.VERB.AKK"])

# ======================================================================= GOV.VERB.GEN
gcard("GOV.VERB.GEN", "Verben mit Genitiv", [
 V("A1", "Der Genitiv zeigt: Etwas gehört einer Person. Einige Verben brauchen auch den Genitiv. Das kommt später.",
   "Fehler: das Auto der Mann. Richtig: das Auto des Mannes.",
   "Genitiv bei Verben: später.",
   examples=["Das ist das Auto **des Mannes**.", "Das ist die Tasche **der Frau**."]),
 V("C1", f"Einige formelle Verben verlangen ein Objekt im Genitiv: {lemmas(GEN_V)}. Bei {lemmas(GEN_V2)} steht die Person im Akkusativ und der Vorwurf im Genitiv. Diese Verben stehen vor allem in gehobenen Texten, in Recht und Verwaltung. Im Alltag sagt man oft etwas anderes, zum Beispiel „sich erinnern an“ statt „gedenken“.",
   "Fehler: Wir gedenken die Opfer. Richtig: Wir gedenken der Opfer.",
   "Selten, formell, Genitiv: gedenken, bedürfen, sich bedienen.",
   table=[["Verb", "Beispiel"],
          ["gedenken", "Wir gedenken **der Opfer**."],
          ["bedürfen", "Das Projekt bedarf **einer Genehmigung**."],
          ["sich bedienen", "Er bedient sich **eines Tricks**."],
          ["sich vergewissern", "Sie vergewissert sich **der Richtigkeit** der Zahlen."],
          ["sich enthalten", "Der Abgeordnete enthält sich **der Stimme**."],
          ["sich erfreuen", "Sie erfreut sich **bester Gesundheit**."],
          ["beschuldigen", "Man beschuldigt ihn **des Betrugs**."],
          ["anklagen", "Die Staatsanwaltschaft klagt ihn **des Diebstahls** an."],
          ["verdächtigen", "Man verdächtigt sie **der Steuerhinterziehung**."]]),
], gov_patterns({
 ("gen", "akk"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Akkusativ statt Genitiv"),
 ("gen", "dat"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Dativ statt Genitiv"),
 ("gen", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Nominativ statt Genitiv"),
}), lex=dict(case="gen", verbs=GEN_V + GEN_V2), see_also=["GOV.PREP.GEN"])

# ======================================================================= GOV.VERB.FEST
gcard("GOV.VERB.FEST", "Verben mit fester Präposition", [
 V("A1", "Einige Verben haben eine Präposition. Die Präposition bestimmt den Kasus. Verb und Präposition gehören zusammen. Zum Beispiel: Ich freue mich auf das Wochenende.",
   "Fehler: Ich freue mich auf dem Wochenende. Richtig: Ich freue mich auf das Wochenende.",
   "Verb und Präposition gehören zusammen.",
   examples=["Ich freue mich auf **das Wochenende**.", "Ich treffe mich mit **dem Chef**."]),
 V("B1", "Bei diesen Verben verlangt die feste Präposition den Kasus. Bei „auf“, „über“ und „um“ in diesen Verben steht hier immer der Akkusativ, bei „mit“ und „bei“ der Dativ. Man fragt nicht „Wo?“ oder „Wohin?“, sondern lernt Verb und Präposition als Paar.",
   "Fehler: Ich kümmere mich um dem Kunden. Richtig: Ich kümmere mich um den Kunden. („um“ verlangt immer den Akkusativ.)",
   "Verb + Präposition + Kasus als Paket lernen.",
   table=[["Verb + Präposition", "Kasus", "Beispiel"],
          ["sich freuen auf", "Akkusativ", "Ich freue mich **auf den Urlaub**."],
          ["sich freuen über", "Akkusativ", "Ich freue mich **über das Geschenk**."],
          ["sich ärgern über", "Akkusativ", "Er ärgert sich **über den Fehler**."],
          ["sich kümmern um", "Akkusativ", "Sie kümmert sich **um die Kunden**."],
          ["sich bewerben um", "Akkusativ", "Ich bewerbe mich **um die Stelle**."],
          ["sich bewerben bei", "Dativ", "Ich bewerbe mich **bei der Firma**."],
          ["sich vorbereiten auf", "Akkusativ", "Wir bereiten uns **auf den Test** vor."],
          ["sich entscheiden für", "Akkusativ", "Sie entscheidet sich **für das Angebot**."],
          ["sich beschweren über", "Akkusativ", "Er beschwert sich **über den Lärm**."],
          ["sich beschweren bei", "Dativ", "Er beschwert sich **beim Chef**."],
          ["sich treffen mit", "Dativ", "Ich treffe mich **mit dem Kunden**."],
          ["sich anmelden für", "Akkusativ", "Ich melde mich **für den Kurs** an."],
          ["sich anmelden zu", "Dativ", "Ich melde mich **zum Kurs** an."]]),
 V("B2", "Auch andere Verben haben eine feste Präposition: „sprechen über“ und „investieren in“ verlangen den Akkusativ. Bei Präpositionen wie „über“, „in“ oder „auf“ kann man sich leicht irren, weil sie bei Orten Akkusativ oder Dativ haben (Wechselpräpositionen). Bei festen Verben gilt aber die Regel des Verbs. Neue Verben lernst du am besten immer mit Präposition und Kasus.",
   "Fehler: Wir sprechen über dem Plan. Richtig: Wir sprechen über den Plan. („sprechen über“ verlangt den Akkusativ.)",
   "Neues Verb = neue Präposition + Kasus mitlernen.",
   examples=["Wir sprechen über **den Plan**.", "Die Stadt investiert in **neue Software**.", "Ich bewerbe mich um **ein Stipendium**."]),
], gov_patterns({
 ("akk", "dat"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Dativ statt Akkusativ"),
 ("akk", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Nominativ statt Akkusativ"),
 ("dat", "akk"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Akkusativ statt Dativ"),
}), lex=dict(verbs=FEST), see_also=["GOV.PREP.AKK", "GOV.PREP.WECHSEL"])

# ======================================================================= GOV.PREP.AKK
gcard("GOV.PREP.AKK", "Präpositionen mit Akkusativ", [
 V("A1", "Nach „für“ und „ohne“ steht immer der Akkusativ. Nur maskulin ändert sich: der wird den, ein wird einen.",
   "Fehler: Das ist für der Chef. Richtig: Das ist für den Chef.",
   "für, ohne: immer den, die, das.",
   table=[["", "Nominativ", "Akkusativ"],
          ["maskulin", "der Mann", "für den Mann"],
          ["feminin", "die Frau", "für die Frau"],
          ["neutral", "das Kind", "ohne das Kind"],
          ["Plural", "die Kinder", "ohne die Kinder"]]),
 V("A2", f"Diese Präpositionen haben immer den Akkusativ: {pl(PAKK[:5])}, dazu „bis“. Merkhilfe: FUDGEBO (für, um, durch, gegen, entlang, bis, ohne). Bei „bis“ steht das Nomen oft ohne Artikel (bis Montag). Bei einem Ort sagt man „bis zum“ mit Dativ. Kurzformen: fürs (für das), durchs (durch das), ums (um das).",
   "Fehler: Wir gehen durch dem Park. Richtig: Wir gehen durch den Park.",
   "FUDGEBO: für, um, durch, gegen, entlang, bis, ohne.",
   table=[["Präposition", "Beispiel"],
          ["durch", "Wir gehen **durch den Park**."],
          ["für", "Das Geschenk ist **für den Chef**."],
          ["gegen", "Ich bin **gegen den Plan**."],
          ["ohne", "Wir starten **ohne den Chef**."],
          ["um", "Wir sitzen **um den Tisch**."],
          ["bis", "Das Angebot gilt **bis nächsten Freitag**."]]),
 V("B1", "Auch „entlang“ verlangt den Akkusativ, wenn es nach dem Nomen steht: den Fluss entlang. Vor dem Nomen (formell) steht der Genitiv: entlang des Flusses. Bei „gegen“ und „um“ gibt es auch Zeitangaben: gegen Abend (ohne Artikel), um die Mittagszeit.",
   "Fehler: Wir fahren der Straße entlang. Richtig: Wir fahren die Straße entlang.",
   "entlang: nach dem Nomen Akkusativ (den Weg entlang).",
   examples=["Wir gehen **den Fluss** entlang.", "Sie fährt **die Hauptstraße** entlang.", "Das Team arbeitet **ohne einen Plan**."]),
 V("B2", "Diese Präpositionen haben auch feste Verbindungen mit Verben, zum Beispiel „sich kümmern um“, „sich entscheiden für“, „sich bewerben um“. Auch dort steht der Akkusativ. Die Präpositionen durch, für, gegen, ohne und um sind keine Wechselpräpositionen: Es gibt keine Wahl zwischen Akkusativ und Dativ.",
   "Fehler: Wir entscheiden uns für dem Angebot. Richtig: Wir entscheiden uns für das Angebot.",
   "Hier gibt es keine Wahl: nur Akkusativ.",
   examples=["Wir entscheiden uns **für das Angebot**.", "Der Betriebsrat stimmt **gegen den Vorschlag**."]),
], gov_patterns({
 ("akk", "dat"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Dativ statt Akkusativ"),
 ("akk", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Nominativ statt Akkusativ"),
 ("akk", "gen"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Genitiv statt Akkusativ"),
}), lex=dict(case="akk", preps=PAKK), see_also=["GOV.PREP.WECHSEL", "GOV.VERB.AKK"])

# ======================================================================= GOV.PREP.DAT
gcard("GOV.PREP.DAT", "Präpositionen mit Dativ", [
 V("A1", "Nach „aus“, „bei“, „mit“, „nach“, „von“ und „zu“ steht immer der Dativ. Der Artikel ändert sich: der wird dem, die wird der, das wird dem.",
   "Fehler: Wir fahren mit den Bus. Richtig: Wir fahren mit dem Bus.",
   "aus, bei, mit, nach, von, zu: immer Dativ.",
   table=[["", "Nominativ", "Dativ"],
          ["maskulin", "der Zug", "mit dem Zug"],
          ["feminin", "die Frau", "von der Frau"],
          ["neutral", "das Kind", "bei dem Kind"],
          ["Plural", "die Kinder", "mit den Kindern"]]),
 V("A2", f"Diese Präpositionen haben immer den Dativ: {pl(PDAT)}. Merkhilfe: aus, außer, bei, mit, nach, seit, von, zu. Auch bei „zu“ und „nach“ mit einer Richtung steht immer der Dativ: Ich gehe zum Arzt. Kurzformen: zum (zu dem), zur (zu der), beim (bei dem), vom (von dem). Im Dativ Plural bekommt das Nomen meistens ein -n.",
   "Fehler: Ich wohne seit ein Jahr hier. Richtig: Ich wohne seit einem Jahr hier.",
   "aus, außer, bei, mit, nach, seit, von, zu: immer Dativ.",
   table=[["Präposition", "Beispiel"],
          ["aus", "Sie kommt **aus der Schweiz**."],
          ["außer", "Alle sind da, außer **dem Chef**."],
          ["bei", "Ich arbeite **bei einer Bank**."],
          ["mit", "Wir fahren **mit dem Zug**."],
          ["nach", "**Nach dem Meeting** gehen wir essen."],
          ["seit", "Ich wohne **seit einem Jahr** hier."],
          ["von", "Das ist ein Geschenk **von meiner Kollegin**."],
          ["zu", "Ich gehe **zum Arzt**."],
          ["ab", "Das Angebot gilt **ab dem ersten Mai**."]]),
 V("B1", "„Gegenüber“ steht vor oder nach dem Nomen: gegenüber dem Bahnhof oder dem Bahnhof gegenüber. Mit einem Pronomen steht es meistens danach: mir gegenüber. Bei „zu“ und „nach“ fragt man oft „Wohin?“, trotzdem steht der Dativ. Das ist anders als bei den Wechselpräpositionen, wo „Wohin?“ den Akkusativ bedeutet.",
   "Fehler: Wir gehen zu den Arzt. Richtig: Wir gehen zum Arzt (zu dem Arzt).",
   "zu und nach: auch bei „Wohin?“ immer Dativ.",
   examples=["Das Café liegt **dem Bahnhof** gegenüber.", "Wir fahren **zu dem Kunden** nach Bonn.", "**Von der Abteilung** bekomme ich Hilfe."]),
 V("C1", f"In formellen Texten kommen auch {pl(PDAT_C1)} mit dem Dativ vor. Beispiele: gemäß dem Vertrag, entgegen den Erwartungen. Sie stehen vor oder nach dem Nomen und sind selten in der Alltagssprache.",
   "Fehler: Gemäß der Vertrag ... Richtig: Gemäß dem Vertrag ...",
   "Formell, aber trotzdem Dativ: gemäß, entgegen.",
   examples=["**Gemäß dem Vertrag** zahlt der Kunde in 30 Tagen.", "**Entgegen den Erwartungen** war das Projekt ein Erfolg."]),
], gov_patterns({
 ("dat", "akk"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Akkusativ statt Dativ"),
 ("dat", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Nominativ statt Dativ"),
 ("dat", "gen"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Genitiv statt Dativ"),
}), lex=dict(case="dat", preps=PDAT + PDAT_C1), see_also=["GOV.PREP.WECHSEL", "GOV.VERB.DAT"])

# ======================================================================= GOV.PREP.GEN
gcard("GOV.PREP.GEN", "Präpositionen mit Genitiv", [
 V("A1", "Der Genitiv zeigt: Etwas gehört einer Person. Auch nach „wegen“ steht der Genitiv. Das kommt später.",
   "Fehler: das Auto der Mann. Richtig: das Auto des Mannes.",
   "Genitiv bei Präpositionen: später.",
   examples=["Das ist das Auto **des Mannes**.", "Das ist die Tasche **der Frau**."]),
 V("B1", f"Diese Präpositionen haben den Genitiv: {pl(PGEN_B1)}. Maskulin und neutral bekommen den Artikel „des“ und das Nomen meistens -(e)s. Feminin und Plural haben „der“. In der gesprochenen Sprache hört man oft den Dativ („wegen dem Wetter“). In der Schule und im Beruf schreibt man den Genitiv.",
   "Fehler: Wegen dem Stau komme ich später. Richtig: Wegen des Staus komme ich später.",
   "wegen, trotz, während, statt: Genitiv (des/der + -s).",
   table=[["Präposition", "Beispiel"],
          ["wegen", "**Wegen des Staus** komme ich später."],
          ["trotz", "**Trotz des Regens** wandern wir."],
          ["während", "**Während der Besprechung** bleibt das Handy aus."],
          ["statt", "**Statt des Zuges** nehmen wir das Auto."]]),
 V("B2", f"Weitere Präpositionen mit Genitiv, vor allem in der Schrift: {pl(PGEN_B2)}. Sie stehen oft in Mails, Verträgen und Berichten.",
   "Fehler: Innerhalb die Frist müssen Sie zahlen. Richtig: Innerhalb der Frist müssen Sie zahlen.",
   "Schrift und Beruf: Genitiv.",
   table=[["Präposition", "Beispiel"],
          ["aufgrund", "**Aufgrund der Verspätung** fällt das Meeting aus."],
          ["innerhalb", "**Innerhalb der Frist** müssen Sie zahlen."],
          ["außerhalb", "**Außerhalb der Geschäftszeiten** ist das Büro geschlossen."]]),
 V("C1", f"Sehr formelle Präpositionen mit Genitiv: {pl(PGEN_C1)}. Man findet sie in Briefen, Gesetzen und Nachrichten. Bei „binnen“ ist daneben auch der Dativ möglich.",
   "Fehler: Bezüglich Ihre Anfrage ... Richtig: Bezüglich Ihrer Anfrage ...",
   "Formelle Texte: viele kleine Genitiv-Präpositionen.",
   table=[["Präposition", "Beispiel"],
          ["angesichts", "**Angesichts der Lage** warten wir ab."],
          ["anlässlich", "**Anlässlich des Jubiläums** feiert die Firma."],
          ["infolge", "**Infolge des Streiks** fallen Züge aus."],
          ["mittels", "**Mittels eines Formulars** kann man sich anmelden."],
          ["mithilfe", "**Mithilfe des Programms** geht es schneller."],
          ["binnen", "Sie antworten **binnen einer Woche**."],
          ["zugunsten", "**Zugunsten der Umwelt** sparen wir Papier."],
          ["hinsichtlich", "**Hinsichtlich der Kosten** gibt es Fragen."],
          ["bezüglich", "**Bezüglich Ihrer Anfrage** melden wir uns."]]),
], gov_patterns({
 ("gen", "akk"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Akkusativ statt Genitiv"),
 ("gen", "dat"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Dativ statt Genitiv"),
 ("gen", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Nominativ statt Genitiv"),
}), lex=dict(case="gen", preps=PGEN_B1 + PGEN_B2 + PGEN_C1), see_also=["GOV.VERB.GEN", "GOV.PREP.DAT"])

# ======================================================================= GOV.PREP.WECHSEL
gcard("GOV.PREP.WECHSEL", "Wechselpräpositionen: Wo? oder Wohin?", [
 V("A1", "Bei an, auf, in und vor kommt der Kasus von der Frage. Wo ist etwas? Dann steht der Dativ. Wohin geht etwas? Dann steht der Akkusativ.",
   "Fehler: Das Buch liegt auf den Tisch. Richtig: Das Buch liegt auf dem Tisch. (Wo? Dativ)",
   "Wo? Dativ. Wohin? Akkusativ.",
   table=[["Frage", "Kasus", "Beispiel"],
          ["Wo?", "Dativ", "Das Buch liegt **auf dem Tisch**."],
          ["Wo?", "Dativ", "Ich bin **in der Küche**."],
          ["Wohin?", "Akkusativ", "Er geht **in die Küche**."],
          ["Wohin?", "Akkusativ", "Ich fahre **in den Park**."]]),
 V("A2", f"Diese neun Präpositionen sind Wechselpräpositionen: {pl(WECHSEL)}. Die Regel gilt für alle neun: „Wohin?“ (Bewegung, Richtung) = Akkusativ: Ich lege das Buch auf den Tisch. „Wo?“ (Ort, Position) = Dativ: Das Buch liegt auf dem Tisch. Viele Verben bilden ein Paar: Das eine Verb sagt, wo etwas ist, das andere sagt, wohin man etwas bringt. Kurzformen: im (in dem), ins (in das), am (an dem), ans (an das), aufs (auf das).",
   "Fehler: Ich lege das Buch auf dem Tisch. Richtig: Ich lege das Buch auf den Tisch. (Wohin? Akkusativ)",
   "Wo? = Dativ (ruhig). Wohin? = Akkusativ (Bewegung).",
   table=[["Wo? (Dativ)", "Wohin? (Akkusativ)"],
          ["Die Lampe **steht** **neben dem Sofa**.", "Ich **stelle** die Lampe **neben das Sofa**."],
          ["Der Ordner **liegt** **auf dem Regal**.", "Ich **lege** den Ordner **auf das Regal**."],
          ["Das Bild **hängt** **an der Wand**.", "Ich **hänge** das Bild **an die Wand**."],
          ["Sie **sitzt** **auf dem Stuhl**.", "Sie **setzt** sich **auf den Stuhl**."]]),
 V("B1", f"Wichtig ist die Frage, nicht das Verb. Mit „Wo?“ steht der Dativ, auch bei einer Bewegung im Raum: Er läuft **im Park** (er bleibt im Park). Mit „Wohin?“ steht der Akkusativ: Er läuft **in den Park** (er geht dorthin). Bei Zeitangaben stehen „an“, „in“, „vor“ und „zwischen“ meistens mit dem Dativ: am Montag, im Mai, vor dem Meeting, zwischen zwei Terminen.",
   "Fehler: Das Meeting beginnt vor das Mittagessen. Richtig: Das Meeting beginnt vor dem Mittagessen. (Bei Zeitangaben mit „vor“ steht der Dativ.)",
   "Zeit mit vor, an, in: Dativ (vor dem, am, im).",
   examples=["Der Drucker steht **neben dem Schrank**.", "Wir stellen den Drucker **neben den Schrank**.", "Das Meeting beginnt **vor dem Mittagessen**."]),
 V("B2", "Bei festen Verbindungen aus Verb und Präposition bestimmt das Verb den Kasus, nicht die Frage „Wo?“ oder „Wohin?“: sich freuen auf + Akkusativ, sich beschweren über + Akkusativ, sprechen über + Akkusativ. Das gilt auch, wenn die Präposition sonst eine Wechselpräposition ist. Prüfe deshalb zuerst, ob das Verb eine feste Präposition hat. Wenn nicht, entscheidet die Frage: Wo? Dativ. Wohin? Akkusativ.",
   "Fehler: Wir sprechen über dem Plan. Richtig: Wir sprechen über den Plan. („sprechen über“ hat immer den Akkusativ.)",
   "Erst: Feste Verbindung? Dann: Wo? oder Wohin?",
   examples=["Wir sprechen **über den Plan**.", "Sie freut sich **auf die Reise**.", "Der Bericht liegt **unter dem Ordner**."]),
], gov_patterns({
 ("dat", "akk"): ("„{given}“ ist {case_given_de} (Wohin?). {trigger_de} Richtig: „{expected}“.", "Akkusativ statt Dativ (Wo?)"),
 ("akk", "dat"): ("„{given}“ ist {case_given_de} (Wo?). {trigger_de} Richtig: „{expected}“.", "Dativ statt Akkusativ (Wohin?)"),
 ("dat", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Nominativ statt Dativ"),
 ("akk", "nom"): ("„{given}“ ist {case_given_de}. {trigger_de} Richtig: „{expected}“.", "Nominativ statt Akkusativ"),
}), lex=dict(preps=WECHSEL), see_also=["GOV.PREP.AKK", "GOV.PREP.DAT"])
