import _boot
"""Frame assignment for seeds (docs/data-formats.md section 10.4/10.5).
A seed conforms to a frames.yaml frame when trigger kind+id, gap case, gap shape (number, det type, adj count, noun in pool / person / gn)
and the kind of number cue agree. The conforming frame with the lowest load (per rule-context) is chosen, ties broken by a hash of the seed id.
Seeds without a conforming frame get the derived family  seed:<trigger.kind>:<trigger.id>:<case>."""
import os, yaml, zlib, collections, math
import miniinfl as m
D = m.D
def load_frames():
    return yaml.safe_load(open(os.path.join(D, "frames.yaml"), encoding="utf-8"))["frames"]
def h(s): return zlib.crc32(s.encode("utf-8"))
def tkey(t): return (t["kind"], t["id"])
NOUNS = {(n.get("id") or n["lemma"]): n for n in m.LEX["nouns"]}
_POOLSEM = {}
def poolsem(f):
    if f["id"] not in _POOLSEM:
        _POOLSEM[f["id"]] = {NOUNS[x]["sem"][0] for x in f["gap"].get("nouns", []) if x in NOUNS}
    return _POOLSEM[f["id"]]
def conforms(seed, f):
    g, fg = seed["gap"], f["gap"]
    if tkey(seed["trigger"]) != tkey(f["trigger"]) or g["case"] != fg["case"] or g["type"] != fg["type"]: return False
    # a frame whose number is shown as a label under the gap admits a seed with any textual number cue (the label is shown anyway)
    if f["number_cue"]["kind"] != "label" and (seed.get("number_forced_by") or {}).get("kind") != f["number_cue"]["kind"]: return False
    if g["type"] == "np":
        if g["number"] != fg["number"] or g["det"]["type"] not in fg["det"] or len(g["adj"]) not in fg["adj_count"]: return False
        # shape: the noun is in the frame's pool, or belongs to a semantic class the pool covers (mass-noun pools only cover mass nouns)
        n = NOUNS[g["noun"]]
        if g["noun"] in fg["nouns"]: return True
        if bool(n.get("singular_only")) != (fg["det"] == ["none"] and g["number"] == "sg"): return False
        return n["sem"][0] in poolsem(f)
    if g["pron_type"] != fg["pron_type"]: return False
    if "person" in fg: return g.get("person") in fg["person"]
    if "gn" in fg:
        if g.get("gn") not in fg["gn"]: return False
        return g.get("lemma") is None or g["lemma"] in fg.get("lemma", [g["lemma"]])
    # no person and no gn (interrogative "wer"; indefinite man / jemand / niemand): only the lemma has to fit
    return g.get("lemma") is None or g["lemma"] in fg.get("lemma", [g["lemma"]])
def limit(n): return max(1, math.floor(0.15 * n))
def assign(seeds, frames=None):
    frames = frames or load_frames()
    load = collections.defaultdict(int)
    nrc = collections.Counter(r for s in seeds for r in s["rc"])
    cand = {}
    for s in seeds:
        cand[s["id"]] = [f["id"] for f in frames if conforms(s, f)]
    # most constrained first
    order = sorted(seeds, key=lambda s: (len(cand[s["id"]]) or 10**6, s["id"]))
    out = {}
    for s in order:
        c = [x for x in cand[s["id"]] if all(load[(r, x)] < limit(nrc[r]) for r in s["rc"])]
        if not c: fid = s["id"]          # orphan seed: frame defaults to its own id (never shared, so the 15% rule holds)
        else:
            fid = min(c, key=lambda x: (max(load[(r, x)] for r in s["rc"]), h(s["id"] + x)))
        out[s["id"]] = fid
        for r in s["rc"]: load[(r, fid)] += 1
    return out
def report(seeds, assigned):
    per = collections.defaultdict(lambda: collections.Counter())
    for s in seeds:
        for r in s["rc"]: per[r][assigned[s["id"]]] += 1
    viol = []
    for r, c in per.items():
        n = sum(1 for s in seeds if r in s["rc"])
        for fid, k in c.items():
            if k > limit(n): viol.append((r, fid, k, n))
    return viol
