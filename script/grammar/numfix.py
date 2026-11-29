import _boot
"""Makes every NP-gap seed number-forced (docs/data-formats.md section 10).
fix(sentence, gap, cefr) -> (new_sentence, cue_dict) or (None, reason). Deterministic (hash-based choice).
Tail clauses are generated from small predicate banks keyed by the semantic class of the gap noun."""
import re, zlib, os
import miniinfl as m
import numcheck as nc
import tailrules as tr
LV = "A1 A2 B1 B2 C1".split()
NOUN = {(n.get("id") or n["lemma"]): n for n in m.LEX["nouns"]}
PERSON = {"person", "role", "organisation"}
THING = {"device", "object", "software", "vehicle", "food", "place", "nature", "animal", "body"}
# (cefr, pre, verb_sg, verb_pl, classes or None, sems or None)  relative: "pre verb"; V2 (denn/und): "verb pre"
BANK = [
 # (cefr, pre, verb_sg, verb_pl, restricted to primary sem classes or None). Relative clauses only (owner 2026-10: no "denn er ist sehr nett" fillers);
 # no class-free generic clauses either ("sehr wichtig", "sehr gut", "uns bekannt"): a noun without a concrete clause simply gets no tail.
 ("A1", "nicht teuer", "ist", "sind", {"device", "object", "software", "vehicle", "food", "service", "money"}),
 ("A1", "sehr nett", "ist", "sind", {"person", "role"}), ("A1", "neu hier", "ist", "sind", {"person", "role", "device", "object", "software"}),
 ("A1", "heute Zeit", "hat", "haben", {"person", "role"}), ("A1", "sehr schön", "ist", "sind", {"object", "device", "place", "nature", "vehicle", "food", "event"}),
 ("A2", "uns gut", "gefällt", "gefallen", {"device", "object", "software", "vehicle", "food", "place", "nature", "service", "document"}),
 ("A2", "sehr nützlich", "ist", "sind", {"device", "object", "software", "document", "service", "process", "message", "abstract"}),
 ("A2", "schon lange im Team", "arbeitet", "arbeiten", {"person", "role"}), ("A2", "viel Erfahrung", "hat", "haben", {"person", "role", "organisation"}),
 ("B1", "noch offen", "ist", "sind", {"document", "event", "process", "message", "service", "abstract", "money"}),
 ("B1", "viel Zeit", "braucht", "brauchen", {"process", "document", "event", "service"}),
 ("B1", "gut", "funktioniert", "funktionieren", {"device", "software", "vehicle", "service", "process"}),
 ("B1", "bald fertig", "wird", "werden", {"process", "document", "service", "message"}),
 ("B2", "bald", "stattfindet", "stattfinden", {"event"}),
]
REL = {"m": "der", "f": "die", "n": "das", "pl": "die"}
PER = {"m": "er", "f": "sie", "n": "es", "pl": "sie"}
def h(x): return zlib.crc32(x.encode("utf-8"))
def options(n, cefr, number):
    out = []
    for lv, pre, vs, vp, ok in BANK:
        if LV.index(lv) > LV.index(cefr): continue
        if ok and n["sem"][0] not in ok: continue
        out.append((pre, vs if number == "sg" else vp))
    return out
QUANT_PL = {"A1": ["zwei", "drei"], "A2": ["zwei", "drei", "mehrere", "einige"], "B1": ["zwei", "drei", "mehrere", "einige", "viele"], "B2": ["zwei", "drei", "mehrere", "einige", "viele"], "C1": ["zwei", "drei", "mehrere", "einige", "viele"]}
DAT_FORM = {"mehrere": "mehreren", "einige": "einigen", "viele": "vielen"}
PREPS_NO_NUM = set()
def _split(sentence):
    i = sentence.index("___")
    head, rest = sentence[:i].rstrip(), sentence[i + 3:]
    mm = re.match(r"^(.*?)(\s*[.!?]*)$", rest, re.S)
    return head, mm.group(1).strip(), mm.group(2)
def _asm(head, mid, tail, punct, embedded=False):
    if embedded: return f"{head} ___ , {tail},{(' ' + mid) if mid else ''}{punct}"
    return f"{head} ___{(' ' + mid) if mid else ''}, {tail}{punct}" if mid else f"{head} ___ , {tail}{punct}"
def fix(sentence, gap, cefr, variant=0):
    if gap["type"] != "np": return sentence, {"kind": "fixed"}
    n = NOUN[gap["noun"]]; case = gap["case"]; number = gap["number"]
    gender = n["gender"] if number == "sg" else "pl"
    det = gap["det"]["type"] if isinstance(gap.get("det"), dict) else None
    key = sentence + gap["noun"] + str(variant)
    errs, cues = nc.check_item(sentence, case, number, gender)
    if not errs: return sentence, {"kind": cues[0][0], "text": cues[0][1], "forces": cues[0][2]}
    if number == "pl" and det == "none" and case != "gen":
        qs = QUANT_PL[cefr]
        prevtok = sentence[:sentence.index("___")].split()[-1:] or [""]
        if prevtok[0].lower() in ("mehr", "weniger", "noch", "viele", "alle", "wenig"): qs = []
        for k in range(len(qs)):
            q = qs[(h(key) + k) % len(qs)]
            if case == "dat": q = DAT_FORM.get(q, q)
            new = sentence.replace("___", q + " ___", 1)
            e2, c2 = nc.check_item(new, case, number, gender)
            if not e2: return new, {"kind": c2[0][0], "text": c2[0][1], "forces": c2[0][2]}
    head, mid, punct = _split(sentence)
    opts = options(n, cefr, number)
    if not opts: return None, "no bank option"
    nouny = bool(re.search(r"[A-ZÄÖÜ][a-zäöüß]", mid))
    order = [opts[(h(key) + k) % len(opts)] for k in range(len(opts))]
    last = "no option passed"
    for pre, verb in order:
        cands = []
        rel = f"{REL[gender]} {pre} {verb}"
        # a relative clause: embedded when something follows the gap ("mit ___, der ... ist, zur Arbeit"), so that it never attaches to a later noun
        cands += [_asm(head, mid, rel, punct, True)] if mid else [_asm(head, mid, rel, punct)]
        for new in cands:
            e2, c2 = nc.check_item(new, case, number, gender)
            if not e2:
                c = c2[-1]
                return new, {"kind": c[0], "text": c[1], "forces": c[2]}
            last = e2[0]
    return None, last

_MAN = None
def manual():
    global _MAN
    if _MAN is None:
        import os
        ns = {}
        exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "src", "numfix_manual.py"), encoding="utf-8").read(), "numfix_manual", "exec"), ns)
        _MAN = ns["MAN"]
    return _MAN
_MAN2 = None
def manual2():
    global _MAN2
    if _MAN2 is None:
        ns = {}
        exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "src", "numfix_manual2.py"), encoding="utf-8").read(), "numfix_manual2", "exec"), ns)
        _MAN2 = ns["MAN2"]
    return _MAN2
def apply(sentence, gap, ans0, cefr):
    """Seed pipeline hook: returns (sentence, cue) ; cue is None when no number-forced version exists (validator reports it)."""
    if gap["type"] != "np": return sentence, {"kind": "fixed"}
    orig = sentence
    out = _apply(sentence, gap, ans0, cefr)
    if tr.bland(out[0] or ""):
        # a hand-written "denn/weil" clause that only praises the noun gives no reason: fall back to the number cue the sentence has without it
        out = _apply(orig, gap, ans0, cefr, hand=False)
        if tr.bland(out[0] or ""):
            # the seed itself carries the filler clause: cut it and let the number cue come from a relative clause (or drop the seed)
            out = _apply(tr.strip_bland(orig), gap, ans0, cefr, hand=False)
    return out

def _apply(sentence, gap, ans0, cefr, hand=True):
    new = manual().get((sentence, ans0)) if hand else None
    if new is not None: sentence = new
    n = NOUN[gap["noun"]]
    gender = n["gender"] if gap["number"] == "sg" else "pl"
    errs, cues = nc.check_item(sentence, gap["case"], gap["number"], gender)
    # round 2: hand-written, more natural clue sentences (keyed by the sentence after round 1)
    new2 = manual2().get((sentence, ans0)) if hand else None
    if new2 is not None:
        sentence = new2
        errs, cues = nc.check_item(sentence, gap["case"], gap["number"], gender)
        if errs: return sentence, None
    if not errs: return sentence, {"kind": cues[0][0], "text": cues[0][1], "forces": cues[0][2]}
    if new is None and gap["number"] == "pl" and gap["det"]["type"] == "none" and gap["case"] != "gen":
        s2, cue = fix(sentence, gap, cefr)
        if s2 is not None and s2 != sentence: return s2, cue
    return sentence, None
