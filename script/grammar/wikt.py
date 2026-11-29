import _boot
"""Reference lookup against the Wiktionary-derived german-nouns CSV (pip: german-nouns, installed --no-deps).
Used only for cross-checking gender / plural / genitive of lexicon nouns."""
import csv, os
import german_nouns
P = os.path.join(list(german_nouns.__path__)[0], "nouns.csv")
_csv = None
def load():
    global _csv
    if _csv is not None: return _csv
    d = {}
    with open(P, newline="", encoding="utf-8") as f:
        r = csv.DictReader(f)
        for row in r:
            d.setdefault(row["lemma"], []).append(row)
    _csv = d
    return d
def forms(row, prefix):
    out = []
    for k, v in row.items():
        if k.startswith(prefix) and v:
            out.append(v)
    return out
def lookup(lemma):
    """returns list of dict(genus, pl:set, gen:set, dat_pl:set)"""
    res = []
    for row in load().get(lemma, []):
        g = row["genus"] or row["genus 1"]
        gs = {row[k] for k in ("genus","genus 1","genus 2","genus 3","genus 4") if row[k]}
        res.append(dict(genus=gs, pl=set(forms(row,"nominativ plural")), gen=set(forms(row,"genitiv singular")),
                        dat_pl=set(forms(row,"dativ plural")), dat=set(forms(row,"dativ singular")), pos=row["pos"]))
    return res
