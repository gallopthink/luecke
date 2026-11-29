import _boot
"""Tail-clause plausibility, mirrored in lib/content/tail_audit.rb (keep both lists identical).
A causal/concessive clause (denn, weil, obwohl, aber, da) whose entire predicate is a bland evaluative adjective ("denn sie ist sehr nett") gives no
real reason; every second clause needs a concrete logical relation to the main clause, otherwise the sentence stays one clean sentence."""
import re
CONJ = ["denn", "weil", "obwohl", "aber", "da", "und"]
BLAND = set("nett freundlich wichtig teuer günstig billig schön gut praktisch bequem nützlich lustig witzig interessant einfach spannend lecker toll super hübsch sympathisch normal bekannt schnell gemütlich beliebt hilfreich modern langweilig".split())
FILLER = set("er sie es das dies ist sind wird werden war waren sehr so ganz ziemlich echt wirklich nicht nie immer auch zu viel total richtig schon oft manchmal ein bisschen für uns mir allen gar kein doch eben ja halt nur noch".split())
CLAUSE = re.compile(r",\s*(" + "|".join(CONJ) + r")\s+([^,.!?;]+)")
def bland_clause(clause):
    words = clause.lower().split()
    return bool(set(words) & BLAND) and not (set(words) - BLAND - FILLER)
def bland(sentence):
    """The first denn/weil/obwohl/aber/da clause that is only a bland adjective predicate, else None."""
    for conj, rest in CLAUSE.findall(sentence):
        if conj != "und" and bland_clause(rest): return f"{conj} {rest.strip()}"
    return None
def strip_bland(sentence):
    """The sentence without its bland denn/weil/obwohl/aber/da clause: 'Wir buchen ___, denn es ist nicht teuer.' -> 'Wir buchen ___.'"""
    out = sentence
    for m in CLAUSE.finditer(sentence):
        if m.group(1) != "und" and bland_clause(m.group(2)): out = out.replace(m.group(0), "", 1)
    out = out.replace(" ,", ",").strip()
    return out if out[-1:] in ".!?" else out + "."
