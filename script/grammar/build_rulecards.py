import _boot
import sys, yaml, os
sys.path.insert(0, "src")
import rulecards_src as rs
OUT = "../../data/grammar/rulecards"
os.makedirs(OUT, exist_ok=True)
for f in os.listdir(OUT):
    if f.endswith(".yml"): os.remove(os.path.join(OUT, f))
class D(yaml.SafeDumper):
    def ignore_aliases(self, data): return True
import rulecards_gov_src as gov
SEE = dict(NOM=["GOV.ERKENNEN"], AKK=["GOV.VERB.AKK", "GOV.PREP.AKK", "GOV.ERKENNEN"],
           DAT=["GOV.VERB.DAT", "GOV.VERB.DATAKK", "GOV.PREP.DAT", "GOV.PREP.WECHSEL"], GEN=["GOV.PREP.GEN", "GOV.VERB.GEN", "GOV.ERKENNEN"],
           ALL=["GOV.ERKENNEN", "GOV.VERB.AKK", "GOV.VERB.DAT", "GOV.PREP.WECHSEL"], VERB=["GOV.ERKENNEN"])
SEE_BY_ID = {"ADJ.MIXED": "ALL", "ADJ.STRONG": "ALL", "ADJ.WEAK": "ALL", "ART.AKK": "AKK", "ART.DAT": "DAT", "ART.GEN": "GEN", "ART.NOM": "NOM",
             "NOUN.DATPL": "DAT", "NOUN.GEN": "GEN", "NOUN.NDECL": "ALL", "NOUN.PL": "ALL", "PRON.DEM": "ALL", "PRON.INT": "ALL", "PRON.INDEF": "ALL", "PRON.PERS.AKK": "AKK",
             "PRON.PERS.DAT": "DAT", "PRON.PERS.GEN": "GEN", "PRON.PERS.NOM": "NOM", "PRON.POSS": "ALL", "PRON.REL": "ALL", "VERB.WERDEN": "VERB", "WO.NEBENSATZ": "VERB", "WO.HAUPTSATZ": "VERB",
             "WO.FRAGE": "VERB", "WO.MITTELFELD": "VERB", "WO.INFINITIV": "VERB", "PREP.ORT": "VERB", "PREP.ZEIT": "VERB", "PREP.VERB": "VERB", "PREP.PRONADV": "VERB"}
SEE_OWN = {"PREP.ORT": ["GOV.PREP.WECHSEL", "GOV.PREP.DAT"], "PREP.ZEIT": ["GOV.PREP.DAT", "GOV.PREP.AKK"], "PREP.VERB": ["GOV.PREP.AKK", "GOV.PREP.DAT"], "PREP.PRONADV": ["GOV.PREP.AKK", "GOV.PREP.DAT"],
            "PRON.REFL.AKK": ["GOV.VERB.AKK", "GOV.VERB.FEST"], "PRON.REFL.DAT": ["GOV.VERB.DATAKK"]}
for c in rs.CARDS:
    c["see_also"] = SEE_OWN.get(c["id"]) or SEE[SEE_BY_ID[c["id"]]]
ALL_CARDS = rs.CARDS + gov.GCARDS
assert len({c["id"] for c in ALL_CARDS}) == len(ALL_CARDS)
ids = {c["id"] for c in ALL_CARDS}
for c in ALL_CARDS:
    for x in c.get("see_also", []): assert x in ids and x != c["id"], (c["id"], x)
for c in ALL_CARDS:
    doc = dict(version=1, id=c["id"], covers=c["covers"], reviewed=False,
               reviewed_by="nicht geprüft (KI-Entwurf von grammar-linguist; Review durch Muttersprachler nach dem Start)",
               reviewed_at="2026-10-16", title_de=c["title_de"], variants=c["variants"], error_patterns=c["error_patterns"])
    if c.get("kind"): doc["kind"] = c["kind"]
    if c.get("lex"): doc["lex"] = c["lex"]
    if c.get("see_also"): doc["see_also"] = c["see_also"]
    txt = yaml.dump(doc, Dumper=D, allow_unicode=True, sort_keys=False, width=100000, default_flow_style=False)
    open(os.path.join(OUT, c["id"] + ".yml"), "w", encoding="utf-8").write(txt)
    back = yaml.safe_load(txt)
    assert back == doc, c["id"]
    assert isinstance(back["reviewed_at"], str)
print("cards", len(ALL_CARDS))
