import _boot
"""Writes data/grammar/number_test_cases.yaml: the shared fixtures for the number-reading check (docs/data-formats.md section 10.6).
Expectations are written here by hand and asserted against numcheck.py, so the file documents the intended behaviour, not just the output."""
import os, yaml
import numcheck as nc, yamlout as y
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "grammar")
# (sentence, case, declared number, gender of the gap noun (m|f|n|pl) or None, admitted numbers, valid, note)
C = [
 ("Die Teamleiterin dankt ___ für die schnelle Hilfe.", "dat", "pl", None, ["pl", "sg"], False, "ursprüngliches seed.0005: Singular und Plural passen, also mehrdeutig"),
 ("Die Teamleiterin dankt ___ , die letzte Woche so viel geholfen haben.", "dat", "pl", "pl", ["pl"], True, "Folgesatz mit Relativpronomen und Plural-Verb"),
 ("Die Teamleiterin dankt ___ , die letzte Woche so viel geholfen hat.", "dat", "sg", "f", ["sg"], False, "gleiches Genus wie das Subjekt: konkurrierendes Bezugswort"),
 ("Wir haben zwei ___ eingeladen.", "akk", "pl", "pl", ["pl"], True, "Zahlwort direkt vor der Lücke"),
 ("Wir haben ein ___ eingeladen.", "akk", "sg", "n", ["sg"], True, "ein direkt vor der Lücke"),
 ("Wir haben ein paar ___ eingeladen.", "akk", "pl", "pl", ["pl"], True, "ein paar"),
 ("Wir haben mehreren ___ geholfen.", "dat", "pl", "pl", ["pl"], True, "Mengenwort direkt vor der Lücke"),
 ("Wir danken beiden ___ .", "dat", "pl", "pl", ["pl"], True, "beide"),
 ("Jeder ___ kommt heute.", "nom", "sg", "m", ["sg"], True, "jeder + Verb im Singular"),
 ("Viele ___ kommen heute.", "nom", "pl", None, ["pl"], True, "Mengenwort und Plural-Verb"),
 ("Zwei ___ kommt heute.", "nom", "pl", None, [], False, "widersprüchliche Hinweise: gar keine Lesart"),
 ("Heute beginnt ___ um zehn Uhr.", "nom", "sg", None, ["sg"], True, "Subjekt-Lücke: Verb im Singular"),
 ("Heute beginnen ___ um zehn Uhr.", "nom", "pl", None, ["pl"], True, "Subjekt-Lücke: Verb im Plural"),
 ("Er ist ___ in unserer Firma.", "nom", "sg", None, ["sg"], True, "Prädikatsnomen nach „ist“"),
 ("Wir brauchen ___ .", "akk", "sg", None, ["pl", "sg"], False, "kein Hinweis außerhalb der Lücke"),
 ("Ich kenne ___ nicht.", "akk", "sg", None, ["pl", "sg"], False, "kein Hinweis außerhalb der Lücke"),
 ("Wir brauchen ___ , denn er ist sehr wichtig.", "akk", "sg", "m", ["sg"], True, "Anapher „denn er ist“ (maskulin, Singular)"),
 ("Wir brauchen ___ , denn sie ist sehr wichtig.", "akk", "sg", "f", ["sg"], True, "Anapher „denn sie ist“ (feminin, Singular)"),
 ("Wir brauchen ___ , denn sie sind sehr wichtig.", "akk", "pl", "pl", ["pl"], True, "Anapher „denn sie sind“ (Plural)"),
 ("Wir brauchen ___ , denn es ist sehr wichtig.", "akk", "sg", "m", ["pl", "sg"], False, "Pronomen „es“ passt nicht zu einem maskulinen Nomen"),
 ("Wir suchen ___ , der sehr wichtig ist, für das Projekt.", "akk", "sg", "m", ["sg"], True, "eingeschobener Relativsatz direkt nach der Lücke"),
 ("Wir suchen ___ , die sehr wichtig sind, für das Projekt.", "akk", "pl", "pl", ["pl"], True, "eingeschobener Relativsatz im Plural"),
 ("Wir suchen ___ für den Plan, der sehr wichtig ist.", "akk", "sg", "m", ["sg"], False, "Nomen zwischen Lücke und Relativsatz: Bezug unklar"),
 ("Der Chef dankt ___ , denn er ist sehr nett.", "dat", "sg", "m", ["sg"], False, "konkurrierendes Bezugswort „Chef“ (maskulin, Singular)"),
 ("Mit ___ arbeite ich gern zusammen, denn sie sind sehr nett.", "dat", "pl", "pl", ["pl"], True, "Präposition am Satzanfang, Anapher im Plural"),
 ("Wegen ___ bleibt das Büro geschlossen, die sehr wichtig ist.", "gen", "sg", "f", ["sg"], False, "Nomen nach der Lücke vor dem Relativsatz"),
 ("Ich nehme ___ mit. Er ist groß.", "akk", "sg", "m", ["sg"], True, "folgender Satz beginnt mit „Er“ + Singular-Verb: Anapher"),
 ("Wir bestellen ___ heute. Sie kommen morgen.", "akk", "pl", "pl", ["pl"], True, "folgender Satz beginnt mit „Sie“ + Plural-Verb"),
 ("Ich nehme ___ mit. Sie ist groß.", "akk", "sg", "m", ["pl", "sg"], False, "Genus passt nicht: „sie“ + Singular verlangt ein feminines Nomen"),
 ("Wir kennen ___ alle.", "akk", "pl", "pl", ["pl"], True, "„alle“ direkt nach der Akkusativ-Lücke"),
 ("Ich lade ___ ein, obwohl sie wenig Zeit haben.", "akk", "pl", "pl", ["pl"], True, "obwohl + sie + Plural-Verb (Verb am Ende)"),
 ("Der Chef ruft ___ an. Er ist krank.", "akk", "sg", "m", ["sg"], False, "konkurrierendes Bezugswort „Chef“ im Satz"),
 ("Wir haben keine ___ eingeladen.", "akk", "pl", "pl", ["pl", "sg"], False, "keine ist mehrdeutig (keine Frau / keine Frauen): Plural-Lücke abgelehnt"),
 ("Wir haben keine ___ eingeladen.", "akk", "sg", "f", ["pl", "sg"], False, "keine ist mehrdeutig: feminine Singular-Lücke abgelehnt"),
 ("Wir haben kein ___ eingeladen.", "akk", "sg", "n", ["pl", "sg"], False, "kein ist mehrdeutig (kein Kind / kein Wasser): kein Zahlhinweis"),
]
rows = []
for s, case, num, g, adm, valid, note in C:
    a, cues, prob = nc.admitted(s, case, g)
    e, _ = nc.check_item(s, case, num, g)
    assert sorted(a) == sorted(adm), (s, sorted(a), adm)
    assert (not e) == valid, (s, e)
    rows.append(dict(sentence=s, case=case, number=num, gender=g, admitted=sorted(adm), valid=valid, note=note))
out = ["# Gemeinsame Testfälle für die Zahl-Prüfung (docs/data-formats.md Abschnitt 10.6). Erzeugt von script/grammar/gen_number_tests.py.",
       "# admitted = Zahlen, die nach den Hinweisen außerhalb der Lücke zulässig sind; valid = der Eintrag besteht die Prüfung für die deklarierte Zahl.",
       "version: 1", "cases:"]
for r in rows: out.append(y.record(r))
open(os.path.join(D, "number_test_cases.yaml"), "w", encoding="utf-8").write("\n".join(out) + "\n")
d = yaml.safe_load(open(os.path.join(D, "number_test_cases.yaml"), encoding="utf-8"))
assert len(d["cases"]) == len(rows) and all(a == b for a, b in zip(d["cases"], rows))
print("number test cases", len(rows))
