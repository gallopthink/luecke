import _boot
"""Builds data/grammar/number_cues.yaml (docs/data-formats.md section 10.2) from src/cue_verbs.txt."""
import os, yaml
from yamlout import flow
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "grammar")
sg, pl = [], []
EXTRA_SG = ["einlädt", "anfängt", "ankommt", "stattfindet", "aufhört", "mitkommt", "aussieht", "mitbringt", "wiederholt"]
for line in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "src", "cue_verbs.txt"), encoding="utf-8"):
    line = line.split("#")[0].strip()
    if not line: continue
    if line.startswith("+"):
        _, a, b = line.split()
        if a not in sg: sg.append(a)
        if b not in pl: pl.append(b)
        continue
    inf, s3 = line.split()
    if "_" in inf: continue
    pf = {"sein": "sind"}.get(inf, inf)
    if pf not in pl: pl.append(pf)
    if s3 != "-" and s3 not in sg: sg.append(s3)
for e in EXTRA_SG:
    if e not in sg: sg.append(e)
amb = sorted(set(sg) & set(pl))
sg = [x for x in sg if x not in amb]; pl = [x for x in pl if x not in amb]
numerals_sg = ["ein", "eine", "einen", "einem", "einer", "eines", "eins"]
numerals_pl = "zwei drei vier fünf sechs sieben acht neun zehn elf zwölf hundert tausend".split()
quant_sg = "jeder jede jedes jedem jeden jener".split()   # kein/keine sind mehrdeutig (keine Frau / keine Frauen): kein Hinweis
quant_pl = ["viele", "vielen", "einige", "einigen", "mehrere", "mehreren", "wenige", "wenigen", "zahlreiche", "zahlreichen", "ein paar", "etliche", "etlichen", "sämtliche", "alle", "allen"]
coord_pl = ["beide", "beiden"]
# manche/manchen absichtlich nicht aufgenommen (Adjektivendung danach schwankt, siehe docs/04-grammar-notes.md)
def lst(xs): return "[" + ", ".join(xs) + "]"
out = ["# Zahl-Hinweise (docs/data-formats.md Abschnitt 10.2). Alle Formen kleingeschrieben. Erzeugt von script/grammar/gen_number_cues.py.",
       "# Nur 3. Person: ein Verb zählt als Hinweis, wenn es zum Subjekt der Lücke gehört (Subjekt-Lücke im selben Teilsatz, oder Nebensatz/Folgesatz direkt nach der Lücke).",
       "version: 1", "verb_agreement:",
       "  sg: " + lst(sg), "  pl: " + lst(pl), "  ambiguous_forms: " + lst(amb),
       "numerals:", "  sg: " + lst(numerals_sg), "  pl: " + lst(numerals_pl),
       "quantifiers:", "  sg: " + lst(quant_sg), "  pl: " + lst(quant_pl),
       "coordination:", "  pl: " + lst(coord_pl),
       "# Einleiter eines Folgesatzes, der sich auf die Lücke bezieht (Relativpronomen / Anapher), mit Genus/Numerus-Bedingung:",
       "antecedent_markers:",
       "  relative: {m: der, f: die, n: das, pl: die}",
       "  personal: {m: er, f: sie, n: es, pl: sie}",
       "  conjunctions: [denn, und, aber, weil, da, doch, sodass, obwohl]"]
open(os.path.join(D, "number_cues.yaml"), "w", encoding="utf-8").write("\n".join(out) + "\n")
d = yaml.safe_load(open(os.path.join(D, "number_cues.yaml"), encoding="utf-8"))
print("sg", len(d["verb_agreement"]["sg"]), "pl", len(d["verb_agreement"]["pl"]), "amb", d["verb_agreement"]["ambiguous_forms"])
