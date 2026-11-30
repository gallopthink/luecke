import _boot
"""Number-reading checks (docs/data-formats.md section 10): every NP gap of every seed and frame has exactly ONE grammatical number reading,
the declared cue is present, the validator itself passes its fixtures, seeds name a conforming frame, no frame exceeds 15% of an RC's seeds."""
import os, sys, yaml, collections
import miniinfl as m, numcheck as nc, framing
D = m.D
errs = []
def E(w, msg): errs.append((w, msg))
def load(fn): return yaml.safe_load(open(os.path.join(D, fn), encoding="utf-8"))
# 1. number_cues.yaml
C = load("number_cues.yaml")
sg, pl = set(C["verb_agreement"]["sg"]), set(C["verb_agreement"]["pl"])
if sg & pl: E("number_cues", f"forms in both sg and pl: {sorted(sg & pl)}")
if C["verb_agreement"].get("ambiguous_forms"): E("number_cues", "ambiguous_forms must stay empty")
for sec in ("verb_agreement", "numerals", "quantifiers"):
    for n in ("sg", "pl"):
        for w in C[sec][n]:
            if w != w.lower(): E("number_cues", f"{sec}.{n}: {w} not lower-case")
# 2. fixtures: the checker must reproduce the documented behaviour
T = load("number_test_cases.yaml")["cases"]
for t in T:
    a, cues, prob = nc.admitted(t["sentence"], t["case"], t["gender"])
    errs_, _ = nc.check_item(t["sentence"], t["case"], t["number"], t["gender"])
    if sorted(a) != sorted(t["admitted"]): E("fixture", f"{t['sentence']!r}: admitted {sorted(a)} != {t['admitted']}")
    if (not errs_) != t["valid"]: E("fixture", f"{t['sentence']!r}: valid={not errs_} != {t['valid']}")
# 3. seeds
S = load("seed_sentences.yaml")["sentences"]
NOUNS = {(n.get("id") or n["lemma"]): n for n in m.LEX["nouns"]}
FR = {f["id"]: f for f in load("frames.yaml")["frames"]}
kinds = collections.Counter(); n_np = 0
for s in S:
    g = s["gap"]; cue = s.get("number_forced_by")
    if not cue: E(s["id"], "missing number_forced_by"); continue
    kinds[cue["kind"]] += 1
    if g["type"] == "pron":
        if cue["kind"] != "fixed": E(s["id"], "pronoun gap needs number_forced_by.kind fixed")
        continue
    n_np += 1
    n = NOUNS[g["noun"]]
    gender = n["gender"] if g["number"] == "sg" else "pl"
    if cue["kind"] == "fixed": E(s["id"], "np gap cannot use kind fixed"); continue
    if cue.get("forces") != g["number"]: E(s["id"], "number_forced_by.forces != gap.number")
    if cue["kind"] == "label":
        # the number is shown under the gap (Singular / Plural): the sentence only must not contradict it
        adm, _, _ = nc.admitted(s["sentence"], g["case"], gender)
        if g["number"] not in adm: E(s["id"], f"label {g['number']} contradicted by the sentence (admits {sorted(adm)})")
        continue
    e, cues = nc.check_item(s["sentence"], g["case"], g["number"], gender, declared=cue)
    for x in e: E(s["id"], "number: " + x)
    alt = "pl" if g["number"] == "sg" else "sg"
    adm, _, _ = nc.admitted(s["sentence"], g["case"], gender)
    if alt in adm: E(s["id"], f"alternative number {alt} also admitted")
    # frame
    fid = s.get("frame")
    if not fid: E(s["id"], "missing frame"); continue
for s in S:
    fid = s.get("frame")
    if not fid: E(s["id"], "missing frame"); continue
    if fid == s["id"]: continue
    if fid not in FR: E(s["id"], "unknown frame " + fid); continue
    if not framing.conforms(s, FR[fid]): E(s["id"], f"seed does not conform to frame {fid}")
assigned = {s["id"]: s["frame"] for s in S if s.get("frame")}
viol = framing.report(S, assigned)
for r, fid, k, n in viol[:20]: E(r, f"frame {fid} produces {k} of {n} seeds (limit {framing.limit(n)})")
# 4. frames: single number, cue present, >= 12 distinct frames per RC is checked in validate_frames.py
for f in FR.values():
    g = f["gap"]
    if g["type"] == "np" and g["number"] not in ("sg", "pl"): E(f["id"], "np frame must have exactly one gap.number")
    if "number_cue" not in f: E(f["id"], "missing number_cue")
print(f"number reading: seeds {len(S)} (np gaps {n_np}); cue kinds {dict(kinds)}; fixtures {len(T)}; frames {len(FR)}; errors {len(errs)}")
for e in errs[:40]: print("ERR", e)
sys.exit(1 if errs else 0)
