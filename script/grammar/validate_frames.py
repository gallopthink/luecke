import _boot
import yaml, re, collections, itertools, os, sys
import miniinfl as m
import numcheck as nc
D = m.D
FR = yaml.safe_load(open(os.path.join(D, "frames.yaml"), encoding="utf-8"))["frames"]
TOP = yaml.safe_load(open(os.path.join(D, "topics.yaml"), encoding="utf-8"))
DOM = {x["id"]: x for x in TOP["domains"]}
VERBS = {v["id"] for v in m.LEX["verbs"]}; PREPS = {p["id"] for p in m.LEX["prepositions"]}
CEFR = ["A1", "A2", "B1", "B2", "C1", "C2"]
errs = []; warns = []
def E(i, msg): errs.append((i, msg))
BYN = {(n.get("id") or n["lemma"]): n for n in m.LEX["nouns"]}
def NPKEYS(gap):
    if gap["number"] == "pl": return ["pl"]
    return sorted({BYN[x]["gender"] for x in gap.get("nouns", []) if x in BYN})
ids = collections.Counter(f["id"] for f in FR)
for i, n in ids.items():
    if n > 1: E(i, "duplicate id")
RCKEYS = collections.defaultdict(set)
cover = collections.defaultdict(lambda: collections.defaultdict(set))  # rc -> frame -> domains
def add(f, rcs):
    for r in rcs: cover[r][f["id"]] = set(f["domains"])
DETLEM = {"poss": ["mein"], "dem": ["dieser", "jeder", "alle"]}
ADJ = next(a["lemma"] for a in m.LEX["adjectives"] if a["lemma"] == "klein")
LEGACY_IDS = nc._legacy_ids()
def numcheck_frame(f, gap, nouns):
    # legacy (work-centred) frames keep their original sentences: they are checked against the old noun list (see frames_np.MODE)
    nc.LEGACY_ONLY = all((n_.get("id") or n_["lemma"]) in LEGACY_IDS for n_ in nouns)
    i = f["id"]; cue = f.get("number_cue") or {}; num = gap["number"]; case = gap["case"]
    if cue.get("kind") == "verb_agreement":
        e, c = nc.check_item(f["text"], case, num, None)
        for x in e: E(i, "number: " + x)
        if not any(cc[1] == cue.get("text") and cc[2] == num for cc in c): E(i, "declared cue text not found " + str(cue))
    elif cue.get("kind") == "antecedent":
        tails = f.get("slots", {}).get("tail")
        if not isinstance(tails, dict): E(i, "antecedent cue needs keyed slot tail"); return
        for n_ in nouns:
            g = n_["gender"] if num == "sg" else "pl"
            if g not in tails or not tails[g]: E(i, f"no tail for gender {g} (noun {n_['lemma']})"); return
        for g, opts in tails.items():
            for t in opts:
                sent = f["text"].replace("{tail}", t)
                e, c = nc.check_item(sent, case, num, g)
                for x in e: E(i, f"number[{g}] {t!r}: {x}")
    elif cue.get("kind") == "label":
        # the number is shown under the gap (Singular / Plural); the sentence only must not contradict it
        if cue.get("forces") != num: E(i, "label cue forces must equal the gap number")
        for n_ in nouns[:1] or [None]:
            g = None if n_ is None else (n_["gender"] if num == "sg" else "pl")
            adm, _c, probs = nc.admitted(f["text"], case, g)
            if num not in adm: E(i, f"label {num} contradicted by the sentence (admits {sorted(adm)})")
    else: E(i, "unknown number_cue kind " + str(cue.get("kind")))

for f in FR:
    i = f["id"]; t = f["text"]
    if t.count("___") != 1: E(i, "gap count")
    if re.search(r"\s[.,!?;:]", t): E(i, "space before punctuation (e.g. '___ ?')")
    ph = re.findall(r"\{(\w+)\}", t)
    slots = f.get("slots", {})
    gap = f["gap"]
    for p in ph:
        if p not in slots: E(i, "slot undefined " + p)
    for s in slots:
        if s not in ph: E(i, "slot unused " + s)
    for d_ in f["domains"]:
        if d_ not in DOM: E(i, "domain " + d_)
        elif CEFR.index(DOM[d_]["cefr_min"]) > CEFR.index(f["cefr"]): warns.append((i, "domain cefr_min above frame", d_))
    tr = f["trigger"]
    if tr["kind"] == "verb" and tr["id"] not in VERBS: E(i, "verb id " + tr["id"])
    if tr["kind"] == "prep" and tr["id"] not in PREPS: E(i, "prep id " + tr["id"])
    if f["direction"] and f["case_locked"]: E(i, "direction with case_locked")
    if not f["case_locked"] and not f["direction"]: E(i, "unlocked without direction")
    # number forcing (section 10)
    cue = f.get("number_cue")
    if not cue: E(i, "missing number_cue")
    elif gap["type"] == "np":
        if not isinstance(gap["number"], str) or gap["number"] not in ("sg", "pl"): E(i, "np frame needs a single gap.number")
        elif cue.get("forces") != gap["number"]: E(i, "number_cue.forces != gap.number")
    elif cue.get("kind") != "fixed": E(i, "pron frame needs number_cue kind fixed")
    # keyed slots
    def keys_for(name):
        if gap["type"] == "np": return NPKEYS(gap)
        if "gn" in gap: return gap["gn"]
        return gap["person"]
    for s, v in slots.items():
        if isinstance(v, dict):
            ks = keys_for(s)
            if set(ks) - set(v): E(i, f"slot {s} lacks keys {set(ks)-set(v)}")
            for k, x in v.items():
                for xx in (x if isinstance(x, list) else [x]):
                    if not isinstance(xx, str): E(i, f"slot {s}.{k} bad")
        else:
            if not v or not all(isinstance(x, str) for x in v): E(i, "slot list " + s)
    # RC coverage by enumeration
    try:
        if gap["type"] == "np":
            if "nouns" in gap:
                byname = {(n.get("id") or n["lemma"]): n for n in m.LEX["nouns"]}
                for x in gap["nouns"]:
                    if x not in byname: E(i, "unknown noun " + x)
                nouns = [byname[x] for x in gap["nouns"] if x in byname]
                if len(set(gap["nouns"])) != len(gap["nouns"]): E(i, "duplicate nouns in pool")
            else:
                sem = set(gap["noun_sem"]); cmax = gap.get("noun_cefr_max", "C1")
                nouns = [n for n in m.LEX["nouns"] if sem & set(n["sem"]) and CEFR.index(n["cefr"]) <= CEFR.index(cmax) and set(n["domains"]) & set(f["domains"])]
            if len(nouns) < 5: E(i, f"few nouns {len(nouns)}")
            numcheck_frame(f, gap, nouns)
            rcs = set()
            for n in nouns:
                for num in [gap["number"]]:
                    if num == "pl" and n.get("singular_only"): continue
                    for dt in gap["det"]:
                        for ac in gap["adj_count"]:
                            if dt == "indef" and num == "pl": continue
                            if dt == "none" and not (num == "pl" or n.get("singular_only")): continue
                            lems = DETLEM.get(dt, [None])
                            for lem in lems:
                                if dt == "dem" and lem == "alle" and num != "pl": continue
                                if dt == "dem" and lem == "jeder" and num == "pl": continue
                                det = {"type": dt} if not lem else {"type": dt, "lemma": lem}
                                g = dict(type="np", case=gap["case"], number=num, det=det, adj=[ADJ] * ac, noun=n.get("id") or n["lemma"])
                                try: v, fac, ch = m.inflect(g)
                                except ValueError: continue
                                for fc in fac:
                                    r = m.resolve(fc)
                                    if len(r) != 1: E(i, f"resolve {fc} -> {r}")
                                    else: rcs.add(r[0]); RCKEYS[(i, r[0])].add('pl' if num == 'pl' else n['gender'])
            add(f, rcs)
        else:
            rcs = set()
            pt = gap["pron_type"]
            keyvals = gap.get("person") or gap.get("gn") or [None]   # interrogative / man / jemand: no person, no gender
            for k in keyvals:
                g = dict(type="pron", pron_type=pt, case=gap["case"])
                if "person" in gap: g["person"] = k
                elif "gn" in gap: g["gn"] = k
                if pt in ("possessive", "indefinite"): g["lemma"] = gap["lemma"][0]
                v, fac, ch = m.inflect(g)
                for fc in fac:
                    r = m.resolve(fc)
                    if len(r) != 1: E(i, f"resolve {fc} -> {r}")
                    else: rcs.add(r[0]); RCKEYS[(i, r[0])].add(k)
            add(f, rcs)
    except KeyError as e:
        E(i, "KeyError " + str(e))
# the verb drill (werden) and word order (Satzbau) are seed-only: its rule-contexts have no frames and are not part of the frame coverage
allrc = [r["code"] for r in m.TAX["rule_contexts"] if r.get("active", True) is not False and r["attrs"].get("word_class") not in ("verb", "syntax")]
thin = []
for r in allrc:
    fr_ = cover.get(r, {})
    doms = set().union(*fr_.values()) if fr_ else set()
    if len(fr_) < 12 or len(doms) < 2: thin.append((r, len(fr_), sorted(doms)))
# M1: frames per RC within the RC's level or one above ("band"); the selector window is min(15, n-1)
SEEDS = yaml.safe_load(open(os.path.join(D, "seed_sentences.yaml"), encoding="utf-8"))["sentences"]
nseed = collections.Counter(r for sd in SEEDS for r in sd["rc"])
FCEFR = {f["id"]: f["cefr"] for f in FR}
RCL = {r["code"]: r["cefr"] for r in m.TAX["rule_contexts"]}
FBY = {f["id"]: f for f in FR}
def texts_for(f, key):
    """Every distinct sentence text the frame can produce for this gap key (gender / pl / person)."""
    opts = []
    for name, v in f.get("slots", {}).items():
        l = v.get(key, []) if isinstance(v, dict) else v
        l = l if isinstance(l, list) else [l]
        opts.append((name, l or [""]))
    out = {""}
    res = set()
    for combo in itertools.product(*[[(n_, x) for x in l] for n_, l in opts]) if opts else [()]:
        t = f["text"]
        for n_, x in combo: t = t.replace("{" + n_ + "}", x)
        res.add(re.sub(r"\s+", " ", t).strip())
    return res
cov = {}
for r in allrc:
    lv = CEFR.index(RCL[r]); allf = cover.get(r, {})
    band = [x for x in allf if CEFR.index(FCEFR[x]) in (lv, lv + 1)]
    txt = set(); cap = 0; seen_t = set()
    for x in allf:
        ft = set()
        for key in RCKEYS[(x, r)]: ft |= texts_for(FBY[x], key)
        txt |= ft
        fresh = ft - seen_t; seen_t |= ft
        cap += min(3, len(fresh))     # 15% of 20 items = 3 per frame; identical sentence texts count once
    cov[r] = dict(cefr=RCL[r], seeds=nseed.get(r, 0), frames_total=len(allf), frames_band=len(band), window=min(15, max(len(band) - 1, 0)), texts=len(txt), capacity=cap)
short = [(r, c["frames_band"], c["seeds"]) for r, c in cov.items() if c["frames_band"] < 16 and c["seeds"] >= 5]
a1short = [(r, c["frames_band"]) for r, c in cov.items() if c["cefr"] == "A1" and c["frames_band"] < 16]
with open(os.path.join(D, "frame_coverage.yaml"), "w", encoding="utf-8") as fh:
    fh.write("# Erzeugt von script/grammar/validate_frames.py. Rahmen pro Regelkontext (RC) auf dem Niveau des RC oder eine Stufe darüber (frames_band);\n# window = min(15, frames_band - 1) ist die Fenstergröße für die Rahmenauswahl (15%-Regel).\nversion: 1\ncoverage:\n")
    for r, c in sorted(cov.items()):
        fh.write(f"  {r}: {{cefr: {c['cefr']}, seeds: {c['seeds']}, frames_total: {c['frames_total']}, frames_band: {c['frames_band']}, window: {c['window']}, texts: {c['texts']}, capacity: {c['capacity']}}}\n")
print("frames", len(FR), "errors", len(errs), "warnings", len(warns))
for e in errs[:40]: print("ERR", e)
for w in warns[:20]: print("WARN", w)
print("frames per RC at the RC's level or one above (frame_coverage.yaml): min", min(c["frames_band"] for c in cov.values()), "| RCs with >=5 seeds and <16:", len(short), "| A1 RCs with <16:", len(a1short), a1short)
lowcap = sorted((c["capacity"], r) for r, c in cov.items() if c["capacity"] < 24)
print("items reachable per RC with distinct sentence texts and max 3 per frame (capacity): min", min(c["capacity"] for c in cov.values()), "| RCs below 24:", len(lowcap), lowcap[:12])
print("  shortfalls (rc, band frames, seeds):", short)
print("RC with <12 frames or <2 domains:", len(thin))
for t in thin: print("  ", t)
work = sum(1 for f in FR if any(DOM[d_]["work_related"] for d_ in f["domains"])) / len(FR)
print("share frames with work domain", round(work, 2), "levels", collections.Counter(f["cefr"] for f in FR))
allshort = [r for r, c in cov.items() if c["frames_band"] < 16]
sys.exit(1 if (errs or thin or allshort or lowcap) else 0)
