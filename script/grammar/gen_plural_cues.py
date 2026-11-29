import _boot
"""Builds data/grammar/plural_cues.yaml: the words that make a PLURAL idea natural for a low plural_affinity noun
(script/grammar/plural_affinity.py, docs/data-formats.md section 13). Verb agreement, pronouns and tail clauses are deliberately NOT here."""
import os
from yamlout import flow
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "grammar")
numerals = "zwei drei vier fünf sechs sieben acht neun zehn elf zwölf zwanzig dreißig vierzig fünfzig hundert tausend dutzend".split()
quantifiers = ("viele vielen mehrere mehreren einige einigen alle allen beide beiden manche manchen zahlreiche zahlreichen etliche etlichen "
               "sämtliche sämtlichen wenige wenigen unzählige unzähligen diverse diversen paar meisten").split()
L = ["# Plural-Hinweise fuer Nomen mit plural_affinity: low (erzeugt von script/grammar/gen_plural_cues.py).",
     "# Nur Zahlwort / Quantor im Satz AUSSERHALB der Luecke zaehlt; Verbkongruenz, Pronomen und Nebensaetze (\"sie haben viel Erfahrung\") zaehlen nicht.",
     "version: 1", "numerals: " + flow(numerals), "quantifiers: " + flow(quantifiers), ""]
open(os.path.join(D, "plural_cues.yaml"), "w", encoding="utf-8").write("\n".join(L))
print("plural_cues.yaml", len(numerals), len(quantifiers))
