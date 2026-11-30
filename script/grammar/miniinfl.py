import _boot
"""Independent mini-inflector used to validate seed answers. Reads data/grammar/*.yaml only (no shared code with the generators)."""
import yaml, itertools, os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "grammar")
def load(name): return yaml.safe_load(open(os.path.join(D, name), encoding="utf-8"))
PAR = load("paradigms.yaml"); LEX = load("lexicon.yaml"); TAX = load("taxonomy.yaml")
NOUNS = {(n.get("id") or n["lemma"]): n for n in LEX["nouns"]}
ADJS = {a["lemma"]: a for a in LEX["adjectives"]}
def as_list(x): return x if isinstance(x, list) else [x]
INDEF_GROUP = {"man": "indef_man", "jemand": "indef_jemand", "niemand": "indef_jemand", "einer": "indef_einer", "keiner": "indef_einer"}
DEM_STEM = {"dieser":"dies","jener":"jen","jeder":"jed","welcher":"welch","alle":"all"}
def noun_forms(n, case, num):
    """list of noun surface variants (dat pl -n rule etc.) + facets"""
    L = n["lemma"]; fac = []
    if num == "pl":
        if n.get("singular_only"): raise ValueError("pl of singular_only "+L)
        pl = n["plural"]; fac.append(dict(word_class="noun", phenomenon="plural_formation", plural_class=n["plural_class"]))
        if case == "dat" and not pl.endswith(("n","s")):
            return [pl+"n"], fac+[dict(word_class="noun", phenomenon="dat_pl_n")]
        return [pl], fac
    if n["n_decl"]:
        if case == "nom": return [L], fac
        ov = n.get("overrides", {}).get(case+"_sg")
        if ov: f = ov
        else:
            f = L+"n" if L.endswith("e") else L+"en"
            if case == "gen" and L in PAR["nouns"]["n_declension"]["genitive_extra"]: f = PAR["nouns"]["n_declension"]["genitive_extra"][L]
        return [f], fac+[dict(word_class="noun", phenomenon="n_declension", case=case)]
    if case == "gen":
        v = list(n["gen_sg"])
        if n["gender"] in ("m","n"): fac.append(dict(word_class="noun", phenomenon="gen_sg_s"))
        return v, fac
    return [L], fac
def det_forms(det, case, gn):
    t = det["type"]
    if t == "none": return None, None
    if t in ("def","indef","neg"):
        f = PAR["articles"][t]["forms"][case][gn]
        return ([] if f is None else as_list(f)) or None, t
    if t == "poss":
        lem = det["lemma"]; end = PAR["possessives"]["endings"][case][gn]
        stem = lem
        if end and end[0] in "aeiouäöü" and lem in PAR["possessives"]["stem_changes"]:
            sc_ = PAR["possessives"]["stem_changes"][lem]; stem = as_list(sc_)[0]
        return [stem+end], "poss"
    if t == "dem":
        lem = det["lemma"]
        if lem == "alle":
            if gn != "pl": raise ValueError("alle only pl")
        if lem in PAR["demonstratives"]["no_plural"] and gn == "pl": raise ValueError(lem+" no plural")
        return [DEM_STEM[lem]+PAR["demonstratives"]["endings"][case][gn]], "dem"
    raise ValueError(t)
def det_chip(det, gender, plural=False):
    """Owner decision A-37: the determiner chip is the plain nominative singular form of the noun's own gender.
    Exception: in a plural gap the negation and possessive chips are the bare lemma (kein, mein), so the ending is not given away."""
    t = det["type"]
    if t == "dem" and det.get("lemma", "").endswith("er"): return det["lemma"][:-2] + "e"
    if plural and t == "neg": return PAR["articles"]["neg"]["lemma"]
    if plural and t == "poss" and det.get("lemma"): return det["lemma"]
    if t == "dem" and det["lemma"] == "alle": return "alle"
    f, _ = det_forms(det, "nom", gender)
    return f[0]
def adj_stem(a): 
    ad = ADJS[a]; 
    if ad.get("stem"): return ad["stem"]
    if ad["lemma"].endswith("e"): raise ValueError("adj ending in -e needs stem: "+a)
    return ad["lemma"]
def inflect(g):
    """returns (variants, facets-with-slot, chips)"""
    ty = g["type"]
    if ty == "pron":
        pt = g["pron_type"]; c = g["case"]
        if pt == "personal":
            f = PAR["pronouns"]["personal"][g["person"]][c]; chip = PAR["pronouns"]["personal"][g["person"]]["nom"]
            return as_list(f), [dict(word_class="pron", pron_type="personal", case=c, person=g["person"])], [chip]
        if pt == "reflexive":
            f = PAR["pronouns"]["reflexive"][g["person"]][c]
            return as_list(f), [dict(word_class="pron", pron_type="reflexive", case=c, person=g["person"])], [as_list(PAR["pronouns"]["personal"][g["person"]]["nom"])[0]]
        if pt == "relative":
            f = PAR["pronouns"]["relative"][g["gn"]][c]
            return as_list(f), [dict(word_class="pron", pron_type="relative", case=c, gn=g["gn"])], [as_list(PAR["pronouns"]["relative"][g["gn"]]["nom"])[0]]
        if pt == "possessive":
            f = PAR["pronouns"]["possessive"][g["lemma"]][c][g["gn"]]
            return as_list(f), [dict(word_class="pron", pron_type="possessive", case=c, gn=g["gn"])], [det_forms(dict(type="poss", lemma=g["lemma"]), "nom", g["gn"])[0][0]]
        if pt == "demonstrative":
            f = PAR["pronouns"]["demonstrative"][g["gn"]][c]
            return as_list(f), [dict(word_class="pron", pron_type="demonstrative", case=c, gn=g["gn"])], [as_list(PAR["pronouns"]["demonstrative"][g["gn"]]["nom"])[0]]
        if pt == "interrogative":
            f = PAR["pronouns"]["interrogative"]["wer"][c]
            return as_list(f), [dict(word_class="pron", pron_type="interrogative", case=c)], ["wer"]
        if pt == "indefinite":
            lem = g["lemma"]; cell = PAR["pronouns"]["indefinite"][lem][c]
            if isinstance(cell, dict):
                f = cell[g["gn"]]; chip = lem[:-2]  # ein / kein: the nominative form would give the answer away
            else:
                f = cell; chip = lem
            fac = dict(word_class="pron", pron_type="indefinite", case=c, phenomenon=INDEF_GROUP[lem])
            if "gn" in g: fac["gn"] = g["gn"]
            return as_list(f), [fac], [chip]
    n = NOUNS[g["noun"]]; c = g["case"]; num = g["number"]
    gn = "pl" if num == "pl" else n["gender"]
    det = g["det"]; dt = det["type"]
    if dt == "none" and not (num == "pl" or n.get("singular_only")): raise ValueError("det none needs pl/mass")
    dfs, dtype = det_forms(det, c, gn)
    if dt == "indef" and num == "pl": raise ValueError("indef pl")
    facets = []
    parts = []
    if dfs:
        chip_d = det.get("lemma") or PAR["articles"][dt]["lemma"]
        parts.append(dfs); facets.append(dict(word_class="art", det_type=dt, case=c, gn=gn))
    decl = PAR["adjective"]["after"][dt]
    for a in g.get("adj", []) or []:
        e = PAR["adjective"]["declensions"][decl][c][gn]
        parts.append([adj_stem(a)+e]); facets.append(dict(word_class="adj", decl=decl, case=c, gn=gn))
    nf, nfac = noun_forms(n, c, num)
    parts.append(nf); facets += nfac
    variants = [" ".join(p) for p in itertools.product(*parts)]
    chips = ([det_chip(det, n["gender"], num == "pl")] if dfs else []) + list(g.get("adj", []) or []) + [n["lemma"]]
    return variants, facets, chips
# ---- decision table
def matches(f, attrs):
    for k, v in attrs.items():
        if k not in f: return False
        if isinstance(v, list):
            if f[k] not in v: return False
        elif f[k] != v: return False
    return True
RCS = {r["code"]: r for r in TAX["rule_contexts"]}
def resolve(f):
    best = []; bn = -1
    for r in TAX["rule_contexts"]:
        if r.get("active", True) is False: continue
        if matches(f, r["attrs"]):
            n = len(r["attrs"])
            if n > bn: best, bn = [r["code"]], n
            elif n == bn: best.append(r["code"])
    return best
