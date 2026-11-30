import _boot
"""Hand-written seeds for word order (Satzbau) -> data/grammar/order_seeds.yaml. The gap is a whole clause; its chips are the clause's
words, served scrambled, and the learner writes them in the right order. Owner's correction history (June-November 2026): the verb at the
end after dass / weil / wenn / ob and after question words, the verb group at the end of a subordinate clause, the verb in second place after
a fronted element, the second part of the verb at the end of a main clause. alts: other orders that are just as correct.
The Ruby engine recomputes and checks every seed (grammar:check)."""
import yaml
from yamlout import record
RC = {"ns_konj": "WO.NS.KONJ", "ns_w": "WO.NS.WFRAGE", "ns_gruppe": "WO.NS.VERBGRUPPE", "v2": "WO.V2.VORFELD", "klammer": "WO.KLAMMER"}
CEFR = {"ns_konj": "A2", "ns_w": "B1", "ns_gruppe": "B1", "v2": "A2", "klammer": "A2"}
def why_konj(w): return f"Nach „{w}“ steht das konjugierte Verb am Ende des Nebensatzes."
WHY = {
 "ns_w": lambda w: f"Eine indirekte Frage mit „{w}“ ist ein Nebensatz: Das konjugierte Verb steht am Ende.",
 "ns_gruppe": lambda w: f"Nebensatz mit „{w}“: Das konjugierte Verb steht ganz am Ende, nach dem Infinitiv oder Partizip.",
 "v2": lambda w: "Steht etwas anderes am Satzanfang (Zeit, Ort, ein ganzer Nebensatz), kommt das Verb sofort danach, an zweiter Stelle. Das Subjekt folgt dem Verb.",
 "klammer": lambda w: "Das konjugierte Verb steht an zweiter Stelle, der zweite Teil (Vorsilbe, Infinitiv, Partizip) ganz am Ende.",
}
S = []
def a(kind, before, words, after, dom, alts=(), reg="neutral"):
    S.append((kind, before, words.split(), after, dom, [x.split() for x in alts], reg))
# ---- verb at the end after a conjunction (A2)
K = "ns_konj"
a(K, "Ich bleibe heute zu Hause,", "weil ich krank bin", ".", "gesundheit")
a(K, "Ich glaube,", "dass das Ticket fertig ist", ".", "arbeit_it")
a(K, "Sag mir bitte Bescheid,", "wenn die Schicht beginnt", ".", "arbeit_team")
a(K, "Wir fragen den Kunden,", "ob er den Termin braucht", ".", "arbeit_kunden")
a(K, "Ich weiß,", "dass du viel Arbeit hast", ".", "arbeit_team")
a(K, "Wir gehen spazieren,", "obwohl es regnet", ".", "freizeit")
a(K, "Ruf mich an,", "wenn du Zeit hast", ".", "freunde", reg="informal")
a(K, "Ich bin müde,", "weil die Nacht kurz war", ".", "alltag")
a(K, "Es ist schön,", "dass ihr heute kommt", ".", "party")
a(K, "Die Kollegin fragt,", "ob die App funktioniert", ".", "arbeit_it")
a(K, "Wir brauchen mehr Studenten,", "weil viele Aufträge kommen", ".", "arbeit_team")
a(K, "Ich freue mich,", "dass das Feature gut funktioniert", ".", "arbeit_projekt")
a(K, "Er kommt nicht zur Party,", "weil er morgen arbeitet", ".", "party")
a(K, "Ich schreibe dir,", "sobald ich Neuigkeiten habe", ".", "freunde", reg="informal")
a(K, "Kannst du prüfen,", "ob der Server läuft", "?", "arbeit_it")
a(K, "Das Onboarding dauert länger,", "weil die Unterlagen fehlen", ".", "arbeit_bewerbung")
a(K, "Ich hoffe,", "dass du bald gesund bist", ".", "gesundheit")
a(K, "Wir sagen dem Kunden Bescheid,", "wenn der Fahrer losfährt", ".", "arbeit_kunden")
a(K, "Mir ist egal,", "ob es teuer ist", ".", "einkauf")
a(K, "Wir öffnen eine zweite Schicht,", "damit mehr Studenten kommen", ".", "arbeit_team")
a(K, "Ich nehme den Bus,", "weil mein Fahrrad kaputt ist", ".", "mobilitaet")
a(K, "Sie lacht,", "obwohl sie traurig ist", ".", "gefuehle")
a(K, "Es kann sein,", "dass die Mail nicht ankommt", ".", "arbeit_buero")
a(K, "Wir warten,", "bis der Kunde antwortet", ".", "arbeit_kunden")
# ---- indirect questions: verb at the end (B1)
K = "ns_w"
a(K, "Ich weiß nicht,", "warum wir das überhaupt benutzen", ".", "arbeit_it", alts=["warum wir überhaupt das benutzen"])
a(K, "Kannst du mir sagen,", "wann die Schicht anfängt", "?", "arbeit_team")
a(K, "Weißt du,", "wo der Schlüssel liegt", "?", "wohnen")
a(K, "Ich frage mich,", "wie das funktioniert", ".", "arbeit_it")
a(K, "Sag mir,", "was du brauchst", ".", "freunde", reg="informal")
a(K, "Ich verstehe nicht,", "warum der Auftrag fehlt", ".", "arbeit_kunden")
a(K, "Weißt du eigentlich,", "wer heute Dienst hat", "?", "arbeit_team")
a(K, "Wir prüfen,", "wie viele Studenten kommen", ".", "arbeit_team")
a(K, "Erklär mir bitte,", "was das bedeutet", ".", "bildung", reg="informal")
a(K, "Ich weiß nicht mehr,", "wo mein Handy ist", ".", "alltag")
a(K, "Kannst du nachsehen,", "wann der Zug fährt", "?", "reisen")
a(K, "Frag sie mal,", "warum sie so sauer ist", ".", "familie_streit", reg="informal")
a(K, "Ich habe keine Ahnung,", "was er will", ".", "gefuehle")
a(K, "Wir klären,", "wer die Kosten trägt", ".", "arbeit_finanzen")
a(K, "Hast du gesehen,", "wie spät es ist", "?", "alltag")
a(K, "Ich überlege,", "welche Lösung besser ist", ".", "arbeit_projekt")
a(K, "Sag Bescheid,", "wie lange das Meeting dauert", ".", "arbeit_meeting")
a(K, "Er fragt,", "wohin wir am Wochenende fahren", ".", "urlaub")
a(K, "Mich interessiert,", "was die Kunden sagen", ".", "arbeit_kunden")
a(K, "Weißt du schon,", "wann du Urlaub hast", "?", "arbeit_team")
a(K, "Ich frage den Chef,", "wie viel das kostet", ".", "arbeit_finanzen")
a(K, "Es ist unklar,", "warum die App abstürzt", ".", "arbeit_it")
a(K, "Wir besprechen morgen,", "welches Feature zuerst kommt", ".", "arbeit_projekt")
a(K, "Kannst du mir zeigen,", "wie man das macht", "?", "arbeit_buero")
# ---- verb group at the end of a subordinate clause (B1)
K = "ns_gruppe"
a(K, "Ich glaube,", "dass wir das ändern müssen", ".", "arbeit_projekt")
a(K, "Er sagt,", "dass er den Termin vergessen hat", ".", "arbeit_team")
a(K, "Der Auftrag fehlt,", "weil er gelöscht wurde", ".", "arbeit_kunden")
a(K, "Ich frage,", "ob ich früher gehen kann", ".", "arbeit_team")
a(K, "Wir wissen nicht,", "warum die Schicht storniert wurde", ".", "arbeit_team")
a(K, "Sie ist sauer,", "weil niemand angerufen hat", ".", "familie_streit")
a(K, "Sag Bescheid,", "wenn du früher kommen kannst", ".", "freunde", reg="informal")
a(K, "Es tut mir leid,", "dass ich nicht kommen konnte", ".", "party")
a(K, "Ich bin froh,", "dass das Problem gelöst wurde", ".", "arbeit_it")
a(K, "Wir prüfen,", "ob der Student eingebucht wurde", ".", "arbeit_team")
a(K, "Er ist müde,", "weil er schlecht geschlafen hat", ".", "gesundheit")
a(K, "Kannst du sagen,", "wann die Mail geschickt wird", "?", "arbeit_buero")
a(K, "Ich weiß,", "dass ihr viel gearbeitet habt", ".", "arbeit_team")
a(K, "Das Feature bleibt,", "obwohl es kaum genutzt wird", ".", "arbeit_projekt")
a(K, "Wir warten,", "bis alle unterschrieben haben", ".", "arbeit_recht")
a(K, "Frag ihn,", "ob er mitkommen will", ".", "freunde", reg="informal")
a(K, "Sie lernt Deutsch,", "weil sie in Köln arbeiten möchte", ".", "bildung")
a(K, "Ich hoffe,", "dass wir das schaffen werden", ".", "arbeit_projekt")
a(K, "Es ist schade,", "dass du nicht kommen kannst", ".", "party")
a(K, "Wir wissen,", "dass die Daten gespeichert werden", ".", "arbeit_it")
a(K, "Er hat angerufen,", "weil er den Schlüssel verloren hat", ".", "wohnen")
a(K, "Die Chefin fragt,", "warum wir so lange gebraucht haben", ".", "arbeit_team")
a(K, "Ich bleibe hier,", "bis die Lieferung angekommen ist", ".", "einkauf")
a(K, "Sag mir,", "ob ich das Formular ausfüllen muss", ".", "behoerde", reg="informal")
# ---- verb in second place after a fronted element (A2)
K = "v2"
a(K, "Am Montag", "beginnt die neue Schicht", ".", "arbeit_team")
a(K, "Wenn es regnet,", "bleiben wir zu Hause", ".", "freizeit")
a(K, "Heute Abend", "kocht mein Mann", ".", "familie")
a(K, "Nach dem Meeting", "schicke ich dir die Datei", ".", "arbeit_meeting")
a(K, "Weil der Bus zu spät war,", "kam ich nicht pünktlich", ".", "mobilitaet")
a(K, "Leider", "hat der Kunde abgesagt", ".", "arbeit_kunden")
a(K, "Seit gestern", "funktioniert die App wieder", ".", "arbeit_it")
a(K, "Wenn du willst,", "helfe ich dir", ".", "freunde", reg="informal")
a(K, "Im Sommer", "fahren wir nach Italien", ".", "urlaub")
a(K, "Zum Glück", "war das Ticket noch offen", ".", "arbeit_it")
a(K, "Obwohl ich müde bin,", "gehe ich joggen", ".", "freizeit")
a(K, "Danach", "gehen wir essen", ".", "essen")
a(K, "Ab morgen", "gilt die neue Regel", ".", "arbeit_team")
a(K, "Sobald die Lieferung kommt,", "rufe ich dich an", ".", "einkauf")
a(K, "Am Wochenende", "besuche ich meine Eltern", ".", "familie")
a(K, "Bei uns", "arbeiten viele Studenten", ".", "arbeit_team")
a(K, "Gestern", "habe ich lange geschlafen", ".", "alltag")
a(K, "Als ich ankam,", "war das Büro leer", ".", "arbeit_buero")
a(K, "In Köln", "regnet es oft", ".", "koeln")
a(K, "Wenn der Server ausfällt,", "bekommen wir eine Meldung", ".", "arbeit_it")
a(K, "Jeden Freitag", "treffen wir uns", ".", "freunde")
a(K, "Für die Party", "brauchen wir noch Getränke", ".", "party")
a(K, "Wenn alles klappt,", "sind wir um acht fertig", ".", "arbeit_projekt")
a(K, "Deshalb", "brauchen wir mehr Zeit", ".", "arbeit_projekt")
# ---- second part of the verb at the end of a main clause (A2)
K = "klammer"
a(K, "Der Plan steht. Wir", "fangen morgen an", ".", "arbeit_projekt")
a(K, "Ich habe gerade keine Zeit. Ich", "rufe dich später an", ".", "freunde", reg="informal")
a(K, "Der Zug", "kommt um acht an", ".", "reisen")
a(K, "Für den Ausweis gilt: Du", "musst das Formular ausfüllen", ".", "behoerde", reg="informal")
a(K, "Der Kunde wollte nicht mehr. Wir", "haben den Auftrag storniert", ".", "arbeit_kunden")
a(K, "Die Chefin", "lädt das Team ein", ".", "arbeit_team")
a(K, "Tut mir leid, ich bin krank. Ich", "kann heute nicht kommen", ".", "arbeit_team")
a(K, "Er", "hat die Mail gestern geschickt", ".", "arbeit_buero", alts=["hat gestern die Mail geschickt"])
a(K, "Der Kunde braucht mehr Zeit. Wir", "müssen die Schicht verschieben", ".", "arbeit_team")
a(K, "Sie", "macht das Fenster zu", ".", "wohnen")
a(K, "Ihr", "solltet mehr schlafen", ".", "gesundheit", reg="informal")
a(K, "Der Kunde", "hat nicht geantwortet", ".", "arbeit_kunden")
a(K, "Die App stürzt ab. Ich", "möchte ein Ticket erstellen", ".", "arbeit_it")
a(K, "Das Meeting", "fällt heute aus", ".", "arbeit_meeting")
a(K, "Die Reise war lang. Wir", "sind gestern angekommen", ".", "reisen")
a(K, "Das ist ganz einfach. Du", "kannst die App herunterladen", ".", "tech", reg="informal")
a(K, "Die Schichten sind fertig. Ich", "schalte das Matching ein", ".", "arbeit_it")
a(K, "Er ist unzufrieden. Er", "will den Vertrag kündigen", ".", "arbeit_recht")
a(K, "Die Kinder", "räumen ihr Zimmer auf", ".", "familie")
a(K, "Keine Sorge. Wir", "werden das Problem lösen", ".", "arbeit_projekt")
a(K, "Die Studentin", "hat sich nicht eingebucht", ".", "arbeit_team")
a(K, "Die Präsentation ist fertig. Ich", "lade die Datei hoch", ".", "arbeit_it")
a(K, "Der Laden", "macht um zehn auf", ".", "einkauf")
a(K, "Achtung, Feuerwehrzufahrt! Ihr", "dürft hier nicht parken", ".", "mobilitaet", reg="informal")
lines = ["version: 1", "sentences:"]
for i, (kind, before, words, after, dom, alts, reg) in enumerate(S, 1):
    sid = f"wort.{i:03d}"
    first = words[0]
    why = why_konj(first) if kind == "ns_konj" else WHY[kind](first)
    gap = {"type": "order", "kind": kind, "words": words}
    if alts: gap["alts"] = alts
    rec = {"id": sid, "sentence": f"{before} ___{after}", "gap": gap, "answers": [" ".join(words)] + [" ".join(x) for x in alts], "chips": words,
           "rc": [RC[kind]], "primary": RC[kind], "trigger": {"kind": "construction", "id": f"wortstellung_{kind}", "text_de": why},
           "number_forced_by": {"kind": "fixed"}, "cefr": CEFR[kind], "domain": dom, "register": reg, "frame": sid, "lemmas": []}
    lines.append(record(rec))
open("../../data/grammar/order_seeds.yaml", "w", encoding="utf-8").write("\n".join(lines) + "\n")
d = yaml.safe_load(open("../../data/grammar/order_seeds.yaml", encoding="utf-8"))
assert len(d["sentences"]) == len(S) and all(s["sentence"].count("___") == 1 for s in d["sentences"])
for s in d["sentences"]:
    for alt in s["gap"].get("alts", []): assert sorted(alt) == sorted(s["gap"]["words"]), s["id"]
print("order seeds", len(S))
