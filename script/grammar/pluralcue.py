import _boot
"""Explicit plural cue outside the gap (same algorithm as lib/grammar/plural_cue.rb; fixture data/grammar/plural_cue_cases.yaml).
explicit(sentence_with_gap) -> cue word or None. The cue must stand in the gap's own clause and quantify the gap noun, not another noun:
the next token after the cue is the gap, or a lowercase run that reaches the gap / the clause end before any capitalised word;
a cue behind the gap counts only directly behind it or behind one non-preposition token (floating alle/beide)."""
import os, re, yaml
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "grammar")
_C = yaml.safe_load(open(os.path.join(D, "plural_cues.yaml"), encoding="utf-8"))
CUES = set(_C["numerals"]) | set(_C["quantifiers"])
def _tokens(sentence):
    parts = re.split(r"(?<=[.!?])\s+", sentence.replace("___", " ___ "))
    part = next(p for p in parts if "___" in p)
    clean = lambda t: re.sub(r"[„“”\"'()–—:;?!.]", " ", t).replace(",", " , ").split()
    segs = [[]]
    for t in clean(part):
        if t == ",": segs.append([])
        else: segs[-1].append(t)
    return next(s for s in segs if "___" in s)
PREPS = set("für mit von bei an auf in zu aus nach über unter durch gegen ohne um vor neben zwischen".split())
def explicit(sentence):
    seg = _tokens(sentence)
    g = seg.index("___")
    for i, t in enumerate(seg):
        if i == g or t.lower() not in CUES: continue
        # after the gap only a floating quantifier right behind it or behind one verb ("Wir kennen ___ alle", "Die ___ sind alle da"), never "für alle"
        if i > g and not (i == g + 1 or (i == g + 2 and seg[g + 1].lower() not in PREPS)): continue
        j = i + 1
        while j < len(seg) and seg[j] != "___" and not seg[j][0].isupper() and seg[j].lower() not in CUES: j += 1
        if j >= len(seg) or seg[j] == "___" or seg[j].lower() in CUES: return t.lower()
    return None
def needs_cue(noun_rec, gap):
    return gap.get("type") == "np" and gap.get("number") == "pl" and noun_rec.get("plural_affinity") == "low"
