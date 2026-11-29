import _boot
"""Independent number-reading check (docs/data-formats.md section 10).
admitted(sentence, case, gender) -> (set of admitted numbers, list of cues, list of problems)
A cue only counts when it bears on the gap: adjacent numeral/quantifier, subject agreement of the finite verb in the gap clause (nom gaps),
or the clause that directly follows the gap clause and starts with a relative pronoun / anaphor that agrees with the gap noun."""
import os, re, yaml, functools
import miniinfl as m
D = m.D
CUES = yaml.safe_load(open(os.path.join(D, "number_cues.yaml"), encoding="utf-8"))
SGV = set(CUES["verb_agreement"]["sg"]); PLV = set(CUES["verb_agreement"]["pl"])
NUM = {"sg": set(CUES["numerals"]["sg"]), "pl": set(CUES["numerals"]["pl"])}
QUA = {"sg": set(CUES["quantifiers"]["sg"]), "pl": set(CUES["quantifiers"]["pl"])}
COORD = set(CUES["coordination"]["pl"])
REL = CUES["antecedent_markers"]["relative"]; PER = CUES["antecedent_markers"]["personal"]
CONJ = set(CUES["antecedent_markers"]["conjunctions"])
SUBCONJ = {"dass", "weil", "wenn", "ob", "damit", "obwohl", "sobald", "nachdem", "bevor", "da", "falls", "sodass", "bis", "seit", "sofern", "während"}
SG_DET = {"der", "dem", "des", "das", "ein", "einen", "einem", "eines", "kein", "keinen", "keinem", "mein", "meinen", "meinem", "unser", "unseren", "unserem", "dein", "deinen", "deinem", "sein", "seinen", "seinem", "jeder", "jeden", "jedem", "dieser", "dieses", "diesem", "diesen"}
PL_DET = {"viele", "vielen", "alle", "allen", "einige", "einigen", "mehrere", "mehreren", "wenige", "wenigen", "zwei", "drei", "vier", "fünf", "beide", "beiden", "zahlreiche", "etliche"}
VFINAL_CONJ = {"weil", "da", "sodass", "dass", "wenn", "obwohl", "damit"}

LEGACY_ONLY = False   # frames_np sets this while building the legacy (work-centred) frames: their sentences are checked against the old noun list only
def _legacy_ids():
    import os
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "src", "legacy_nouns.txt")
    return {l.strip() for l in open(p, encoding="utf-8") if l.strip() and not l.startswith("#")}

def noun_forms():
    return _noun_forms(LEGACY_ONLY)

@functools.lru_cache(None)
def _noun_forms(legacy_only):
    idx = {}
    leg = _legacy_ids() if legacy_only else None
    def add(f, g, n):
        idx.setdefault(f, set()).add((g, n))
    for n in m.LEX["nouns"]:
        if leg is not None and (n.get("id") or n["lemma"]) not in leg: continue
        g = n["gender"]; L = n["lemma"]
        add(L, g, "sg")
        for f in n.get("gen_sg", []): add(f, g, "sg")
        if n.get("n_decl"):
            add(L + ("n" if L.endswith("e") else "en"), g, "sg")
        if n.get("plural") and not n.get("singular_only"):
            p = n["plural"]; add(p, "pl", "pl")
            if not p.endswith(("n", "s")): add(p + "n", "pl", "pl")
    return idx

def tokenize(sentence):
    parts = re.split(r"(?<=[.!?])\s+", sentence.replace("___", " ___ "))
    k = next((i for i, p in enumerate(parts) if "___" in p), None)
    clean = lambda t: re.sub(r"[„“”\"'()–—:;?!.]", " ", t).replace(",", " , ").split()
    toks = clean(parts[k] if k is not None else sentence)
    # a directly following sentence that starts with er/sie/es counts as the clause after the gap clause (anaphor)
    if k is not None and k + 1 < len(parts) and "," not in toks[toks.index("___"):]:
        nxt = clean(parts[k + 1])
        if nxt and low(nxt[0]) in set(PER.values()): toks = toks + [","] + nxt
    return toks

def segments(toks):
    segs = [[]]
    for t in toks:
        if t == ",": segs.append([])
        else: segs[-1].append(t)
    return segs

def low(t): return t.lower()

CONTRACTIONS = {"im","am","zum","zur","beim","vom","ins","ans","aufs","ums","fürs"}
PREP_WORDS = {p["lemma"].lower() for p in m.LEX["prepositions"]}

def finite(seg_tokens, initial_subordinate):
    """Return the listed verb token taken as finite verb of the clause, or None."""
    c = [(i, t) for i, t in enumerate(seg_tokens) if (low(t) in SGV or low(t) in PLV) and (t[0].islower() or i == 0)]
    if not c: return None
    return (c[-1] if initial_subordinate else c[0])[1]

def verb_number(t): return "sg" if low(t) in SGV else "pl"

def admitted(sentence, case, gender):
    """gender: m|f|n for sg nouns, 'pl' for plural gap noun candidates, or None (unknown: tail pronoun compat is not checked)."""
    toks = tokenize(sentence)
    segs = segments(toks)
    gi = next(i for i, s in enumerate(segs) if "___" in s)
    seg = segs[gi]; gpos = seg.index("___")
    cues = []; problems = []
    prev = [low(t) for t in seg[:gpos]]
    # 1 adjacent numeral / quantifier / coordination
    if prev:
        p1 = prev[-1]; p2 = " ".join(prev[-2:]) if len(prev) > 1 else ""
        if p2 == "ein paar": cues.append(("quantifier", "ein paar", "pl"))
        elif p1 in COORD: cues.append(("coordination", p1, "pl"))
        else:
            for n_ in ("sg", "pl"):
                if p1 in NUM[n_]: cues.append(("numeral", p1, n_)); break
                if p1 in QUA[n_]: cues.append(("quantifier", p1, n_)); break
    # 1b floating "alle"/"beide" right after an accusative plural gap ("Wir kennen ___ alle.")
    if case == "akk" and gpos + 1 < len(seg) and low(seg[gpos + 1]) in ("alle", "beide"):
        cues.append(("quantifier", low(seg[gpos + 1]), "pl"))
    # 2 subject agreement (nominative gaps)
    if case == "nom":
        sub = bool(seg) and (low(seg[0]) in SUBCONJ or (gi > 0 and low(seg[0]) in ("der", "die", "das", "den", "dem", "denen", "deren")))
        v = finite([t for t in seg if t != "___"], sub)
        if v: cues.append(("verb_agreement", low(v), verb_number(v)))
    # 3 clause directly after the gap clause (relative clause / anaphor)
    if gi + 1 < len(segs) and segs[gi + 1]:
        t = segs[gi + 1]; t0 = low(t[0]); lead = None
        rest = t
        if t0 in CONJ and len(t) > 1: lead = t0; rest = t[1:]
        p = low(rest[0]); kind = None
        if lead is None and p in REL.values(): kind = "rel"
        elif p in PER.values(): kind = "per"
        if kind:
            vfinal = (kind == "rel") or (lead in VFINAL_CONJ)
            v = finite(rest[1:], vfinal)
            if v:
                num = verb_number(v)
                # pronoun / gender compatibility
                pg = {"der": "m", "das": "n", "er": "m", "es": "n"}.get(p)
                ok = True
                if num == "sg":
                    if p in ("die", "sie"): pg = "f"
                    if gender not in (None, pg): ok = False
                    if pg is None: ok = False
                else:
                    if p not in ("die", "sie"): ok = False
                    if gender not in (None, "pl"): ok = False
                if not ok: problems.append(f"tail pronoun '{p}' + '{v}' does not agree with gap noun gender {gender}")
                else:
                    if kind == "per" and any(x == p or (i == 0 and low(x) == p) for i, x in enumerate(seg)): problems.append(f"pronoun '{p}' also occurs in the gap clause (unclear reference)")
                    # attachment: no capitalised word between gap and comma; no other noun of same gender/number in the gap clause
                    after = [x for x in seg[gpos + 1:] if x[0].isupper()]
                    if after and kind == "rel": problems.append(f"noun after the gap before the relative clause: {after}")
                    target = ("pl", "pl") if num == "pl" else (pg, "sg")
                    for j, x in enumerate(seg):
                        if x == "___" or not x[0].isupper(): continue
                        if j == 0 and low(x) in PREP_WORDS: continue   # "Wegen ___" opens the sentence: not the dative plural of "Weg"
                        if 1 <= j <= 3 and (low(seg[0]) in PREP_WORDS or low(seg[0]) in CONTRACTIONS): continue   # noun inside the opening adverbial ("Im Herbst wählen wir ___, der ..."): no antecedent
                        readings = noun_forms().get(x, set())
                        before = low(seg[j - 1]) if j > 0 else ""
                        if before in SG_DET: readings = {r for r in readings if r[1] == "sg"} or readings
                        elif before in PL_DET: readings = {r for r in readings if r[1] == "pl"} or readings
                        for (g2, n2) in readings:
                            if (g2, n2) == target: problems.append(f"competing antecedent '{x}' ({g2},{n2})")
                    cues.append(("antecedent", low(v), num))
    forces = {c[2] for c in cues}
    adm = forces if len(forces) == 1 else ({"sg", "pl"} if not forces else set())
    return adm, cues, problems

def check_item(sentence, case, number, gender, declared=None):
    adm, cues, problems = admitted(sentence, case, gender)
    errs = list(problems)
    if adm != {number}:
        errs.append(f"admitted numbers {sorted(adm)} != {{{number}}} (cues {cues})")
    if declared:
        if declared.get("kind") == "fixed": pass
        else:
            ok = any(c[1] == declared.get("text") and c[2] == declared.get("forces") for c in cues)
            if not ok: errs.append(f"declared cue {declared} not found among detected {cues}")
    return errs, cues
