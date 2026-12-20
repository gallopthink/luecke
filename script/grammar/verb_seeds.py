import _boot
"""Hand-written seeds for the verb drill (werden: wird / wurde / würde / geworden / worden) -> data/grammar/verb_seeds.yaml.
Every sentence carries an unmistakable cue for exactly one form (time word, Konjunktiv trigger, participle context). The answers are
computed from the table below, which mirrors lib/grammar/verb_forms.rb (the Ruby engine recomputes and checks every seed in grammar:check)."""
import yaml
from yamlout import record
T = {
 "praes": {"1sg": "werde", "2sg": "wirst", "3sg": "wird", "1pl": "werden", "2pl": "werdet", "3pl": "werden"},
 "praet": {"1sg": "wurde", "2sg": "wurdest", "3sg": "wurde", "1pl": "wurden", "2pl": "wurdet", "3pl": "wurden"},
 "konj2": {"1sg": "würde", "2sg": "würdest", "3sg": "würde", "1pl": "würden", "2pl": "würdet", "3pl": "würden"},
 "part_voll": "geworden", "part_passiv": "worden"}
RC = {"praes": "VERB.WERDEN.PRAES", "praet": "VERB.WERDEN.PRAET", "konj2": "VERB.WERDEN.KONJ2", "part_voll": "VERB.WERDEN.PART_VOLL", "part_passiv": "VERB.WERDEN.PART_PASSIV"}
WHY = {
 "praes": "Gegenwart oder Zukunft (jetzt, gerade, bald, morgen): „werden“ steht im Präsens.",
 "praet": "Vergangenheit erzählen (gestern, damals, als Kind): „werden“ steht im Präteritum: wurde, wurden.",
 "konj2": "Wunsch oder Möglichkeit (wenn … hätte, an deiner Stelle): „werden“ steht im Konjunktiv II: würde, würden.",
 "part_voll": "Perfekt mit „sein“ (ist … geworden): „werden“ als Vollverb hat das Partizip „geworden“.",
 "part_passiv": "„Das Haus ist gebaut worden“ heißt: Jemand hat das Haus gebaut. In diesem Satz heißt es „worden“, nicht „geworden“. „geworden“ steht nur allein, ohne zweites Verb: Er ist Arzt geworden."}
# (form, person, sentence, cefr, domain, register)
S = []
def a(form, person, sent, cefr, dom, reg="neutral"): S.append((form, person, sent, cefr, dom, reg))
# ---- Präsens
a("praes", "3sg", "Schau mal, gleich ___ es dunkel.", "A2", "alltag")
a("praes", "1sg", "Morgen ___ ich dreißig Jahre alt.", "A2", "familie")
a("praes", "1pl", "Nächstes Jahr ___ wir Eltern.", "A2", "familie")
a("praes", "2sg", "Wenn du so lange arbeitest, ___ du bald müde.", "A2", "arbeit_team")
a("praes", "2pl", "Nächsten Monat ___ ihr Onkel und Tante.", "A2", "familie", "informal")
a("praes", "3sg", "Meine Schwester ___ im nächsten Mai Ärztin.", "A2", "familie")
a("praes", "3pl", "Schau, die Kinder ___ jeden Tag größer.", "A2", "familie")
a("praes", "3sg", "Im Herbst ___ es jetzt früh dunkel.", "A2", "natur")
a("praes", "3sg", "Das Haus ___ gerade gebaut.", "B1", "wohnen")
a("praes", "3pl", "Die Pakete ___ heute noch geliefert.", "B1", "einkauf")
a("praes", "1sg", "Bald ___ ich mein Studium beenden.", "A2", "bildung")
a("praes", "3pl", "Meine Eltern ___ bald Großeltern.", "A2", "familie")
# ---- Präteritum
a("praet", "3sg", "Gestern ___ es plötzlich kalt.", "A2", "natur")
a("praet", "1pl", "Letztes Jahr ___ wir Nachbarn.", "A2", "wohnen")
a("praet", "1sg", "Als Kind ___ ich oft krank.", "A2", "gesundheit")
a("praet", "2sg", "Gestern Abend ___ du ganz still.", "A2", "freunde", "informal")
a("praet", "2pl", "Nach dem Streit ___ ihr sehr laut.", "A2", "familie_streit", "informal")
a("praet", "3sg", "Vor drei Jahren ___ mein Bruder Vater.", "A2", "familie")
a("praet", "3pl", "Vor einem Monat ___ die Preise höher.", "A2", "einkauf")
a("praet", "3sg", "Schon mit 25 Jahren ___ sie damals Chefin.", "A2", "arbeit_team")
a("praet", "3pl", "Gestern ___ die Gäste müde.", "A2", "party")
a("praet", "3sg", "Das Haus ___ 1990 gebaut.", "B1", "wohnen")
a("praet", "1sg", "Letzten Sommer ___ ich fast verrückt vor Hitze.", "B1", "natur", "informal")
a("praet", "3sg", "Damals ___ er sehr schnell wütend.", "B1", "gefuehle", "informal")
# ---- Partizip „geworden“
a("part_voll", None, "Mein Sohn ist letztes Jahr groß ___.", "A2", "familie")
a("part_voll", None, "Die Stimmung ist nach dem Streit schlecht ___.", "A2", "familie_streit")
a("part_voll", None, "Meine Schwester ist Lehrerin ___.", "A2", "familie")
a("part_voll", None, "Es ist plötzlich ganz dunkel ___.", "A2", "alltag")
a("part_voll", None, "Wir sind endlich Freunde ___.", "A2", "freunde")
a("part_voll", None, "Die Suppe ist leider kalt ___.", "A2", "essen")
a("part_voll", None, "Du bist wirklich schnell ___.", "A2", "freizeit", "informal")
a("part_voll", None, "Was ist aus deinem Plan ___?", "B1", "alltag")
a("part_voll", None, "Die Kinder sind nach dem Spielen richtig müde ___.", "A2", "familie")
a("part_voll", None, "Unser Büro ist in diesem Jahr viel zu klein ___.", "B1", "arbeit_buero")
a("part_voll", None, "Er ist nach der Prüfung ganz blass ___.", "B1", "bildung")
a("part_voll", None, "Die Preise sind in den letzten Monaten höher ___.", "B1", "einkauf")
# ---- Konjunktiv II
a("konj2", "1sg", "Wenn ich mehr Zeit hätte, ___ ich öfter Sport machen.", "B1", "freizeit")
a("konj2", "1pl", "Wenn wir reich wären, ___ wir ein Haus kaufen.", "B1", "geld")
a("konj2", "2sg", "Wenn du Hunger hättest, ___ du etwas essen.", "B1", "essen")
a("konj2", "1sg", "An deiner Stelle ___ ich zum Arzt gehen.", "B1", "gesundheit")
a("konj2", "2pl", "Wenn ihr mehr Zeit hättet, ___ ihr besser lernen.", "B1", "bildung", "informal")
a("konj2", "3sg", "Wenn er mehr Geld hätte, ___ er sich ein Auto kaufen.", "B1", "geld")
a("konj2", "3pl", "Wenn sie Zeit hätten, ___ sie uns besuchen.", "B1", "freunde")
a("konj2", "3sg", "Wenn sie jünger wäre, ___ sie noch einmal studieren.", "B1", "bildung")
a("konj2", "1sg", "Wenn ich du wäre, ___ ich die Stelle nehmen.", "B1", "arbeit_bewerbung")
a("konj2", "1pl", "Wenn das Wetter besser wäre, ___ wir draußen essen.", "B1", "essen")
a("konj2", "2sg", "Wenn du mehr schlafen könntest, ___ du dich besser fühlen.", "B1", "gesundheit")
a("konj2", "3pl", "Wenn die Kinder älter wären, ___ sie allein verreisen.", "B1", "familie")
# ---- Partizip „worden“ (Passiv, Perfekt)
a("part_passiv", None, "Das Haus ist letztes Jahr gebaut ___.", "B1", "wohnen")
a("part_passiv", None, "Der Vertrag ist gestern unterschrieben ___.", "B1", "arbeit_recht")
a("part_passiv", None, "Die Rechnung ist schon bezahlt ___.", "B1", "geld")
a("part_passiv", None, "Wir sind zur Party eingeladen ___.", "B1", "party")
a("part_passiv", None, "Das Paket ist heute früh geliefert ___.", "B1", "einkauf")
a("part_passiv", None, "Mein Auto ist gestern repariert ___.", "B1", "mobilitaet")
a("part_passiv", None, "Er ist von allen gelobt ___.", "B1", "arbeit_feedback")
a("part_passiv", None, "Die Tür ist nicht abgeschlossen ___.", "B1", "wohnen")
a("part_passiv", None, "Die Mails sind noch nicht gelesen ___.", "B1", "arbeit_buero")
a("part_passiv", None, "Sie sind rechtzeitig informiert ___.", "B1", "arbeit_projekt")
a("part_passiv", None, "Die Straße ist im Sommer repariert ___.", "B1", "stadt")
a("part_passiv", None, "Das Fenster ist nicht geöffnet ___.", "B1", "wohnen")
# ---- second batch (ids continue; never reorder or insert above: the ids are the seeds' identity in the database)
a("praes", "1pl", "In zwei Wochen ___ wir umziehen.", "A2", "wohnen")
a("praes", "1sg", "Nächste Woche ___ ich meinen Chef fragen.", "A2", "arbeit_team")
a("praes", "2sg", "Bald ___ du es verstehen.", "A2", "bildung")
a("praes", "2pl", "Morgen ___ ihr die Ergebnisse sehen.", "A2", "bildung")
a("praes", "3pl", "Jetzt im Herbst ___ die Tage wieder kürzer.", "A2", "natur")
a("praes", "3sg", "Der Kaffee ___ gerade kalt.", "A2", "essen")
a("praes", "3pl", "Die Zimmer ___ gerade gereinigt.", "B1", "reisen")
a("praes", "3sg", "Ich glaube, es ___ bald regnen.", "A2", "natur")
a("praet", "3sg", "Letzte Woche ___ es auf einmal sehr heiß.", "A2", "natur")
a("praet", "1pl", "Als wir klein waren, ___ wir oft krank.", "A2", "familie")
a("praet", "2sg", "Vor zehn Jahren ___ du Vater.", "A2", "familie", "informal")
a("praet", "2pl", "Gestern ___ ihr ganz nass im Regen.", "A2", "freunde", "informal")
a("praet", "3sg", "Letzten Monat ___ das Wetter endlich besser.", "A2", "natur")
a("praet", "3sg", "Gestern nach der Pause ___ die Sitzung laut.", "B1", "arbeit_meeting")
a("praet", "3pl", "Damals ___ viele Häuser abgerissen.", "B1", "stadt")
a("praet", "3sg", "Der Brief ___ gestern geschrieben.", "B1", "arbeit_buero")
a("part_voll", None, "Der Tee ist leider zu kalt ___.", "A2", "essen")
a("part_voll", None, "Seit Montag ist es richtig heiß ___.", "A2", "natur")
a("part_voll", None, "Was ist denn aus ihm ___?", "B1", "freunde")
a("part_voll", None, "Ihr seid wirklich gute Freunde ___.", "A2", "freunde", "informal")
a("part_voll", None, "Das Kind ist in einem Jahr sehr groß ___.", "A2", "familie")
a("part_voll", None, "Er ist nach dem Studium Lehrer ___.", "A2", "bildung")
a("part_voll", None, "Die Nächte sind im Herbst wieder länger ___.", "A2", "natur")
a("part_voll", None, "Du bist ganz blass ___.", "A2", "gesundheit", "informal")
a("konj2", "1sg", "Ich ___ gern mit dir ins Kino gehen, wenn ich nicht arbeiten müsste.", "B1", "freizeit")
a("konj2", "3pl", "Entschuldigung, ___ Sie mir bitte helfen?", "B1", "behoerde", "formal")
a("konj2", "1sg", "Ich ___ nie ohne Handy verreisen, wenn ich du wäre.", "B1", "reisen", "informal")
a("konj2", "1pl", "Wenn wir mehr Platz hätten, ___ wir einen Hund kaufen.", "B1", "wohnen")
a("konj2", "1pl", "Wenn es nicht so kalt wäre, ___ wir spazieren gehen.", "B1", "freizeit")
a("konj2", "1pl", "An deiner Stelle ___ wir das Angebot annehmen.", "B1", "arbeit_bewerbung")
a("konj2", "2pl", "Wenn ihr Lust hättet, ___ ihr mitkommen.", "B1", "freunde", "informal")
a("konj2", "3sg", "Wenn sie mehr üben könnte, ___ sie besser sprechen.", "B1", "bildung")
a("part_passiv", None, "Alle Gäste sind schon begrüßt ___.", "B1", "party")
a("part_passiv", None, "Der Plan ist leider nie umgesetzt ___.", "B1", "arbeit_projekt")
a("part_passiv", None, "Das Auto ist letzte Woche verkauft ___.", "B1", "mobilitaet")
a("part_passiv", None, "Der Fehler ist noch nicht gefunden ___.", "B1", "tech")
a("part_passiv", None, "Wir sind vom Chef angerufen ___.", "B1", "arbeit_team")
a("part_passiv", None, "Das Zimmer ist gestern gestrichen ___.", "B1", "wohnen")
a("part_passiv", None, "Die Kinder sind vom Lehrer gelobt ___.", "B1", "bildung")
a("part_passiv", None, "Der Kuchen ist nicht gebacken ___.", "B1", "essen")
CAP = {"part_voll": "geworden", "part_passiv": "worden"}
lines = ["version: 1", "sentences:"]
for i, (form, person, sent, cefr, dom, reg) in enumerate(S, 1):
    ans = T[form] if isinstance(T[form], str) else T[form][person]
    gap = {"type": "verb", "lemma": "werden", "verb_form": form}
    if person: gap["person"] = person
    sid = f"werden.{i:03d}"
    rec = {"id": sid, "sentence": sent, "gap": gap, "answers": [ans], "chips": ["werden"], "rc": [RC[form]], "primary": RC[form],
           "trigger": {"kind": "construction", "id": f"werden_{form}", "text_de": WHY[form]},
           "number_forced_by": {"kind": "fixed"}, "cefr": cefr, "domain": dom, "register": reg, "frame": sid, "lemmas": []}
    lines.append(record(rec))
open("../../data/grammar/verb_seeds.yaml", "w", encoding="utf-8").write("\n".join(lines) + "\n")
d = yaml.safe_load(open("../../data/grammar/verb_seeds.yaml", encoding="utf-8"))
assert len(d["sentences"]) == len(S) and all(s["sentence"].count("___") == 1 for s in d["sentences"])
print("verb seeds", len(S))
