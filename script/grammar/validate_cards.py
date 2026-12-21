import _boot
import yaml, glob, os, re, fnmatch, sys, collections
import miniinfl as m
D = m.D
CARDS = {}
errs = []
for f in sorted(glob.glob(os.path.join(D, "rulecards", "*.yml"))):
    c = yaml.safe_load(open(f, encoding="utf-8"))
    if os.path.basename(f) != c["id"] + ".yml": errs.append((f, "file name != id"))
    CARDS[c["id"]] = c
PH = {"given","expected","word","trigger_de","case_expected_de","case_given_de","gn_expected_de","gn_given_de","gn_de","det_type_de","lemma","form_given_de","form_expected_de"}
FACET_KEYS = {"verb_form","word_class","det_type","case","gn","decl","person","pron_type","phenomenon","plural_class","ending","typed"}
TYPED = {"singular","plural_without_dat_n","gen_without_s","ndecl_unchanged","plural_without_umlaut","bare_adjective"}
ENDINGS = {"e","en","er","es","em"}
CEFR = ["A1","A2","B1","B2","C1","C2"]
rcs = [r["code"] for r in m.TAX["rule_contexts"] if r.get("active", True) is not False]
cov = collections.defaultdict(list)
for cid, c in CARDS.items():
    if c.get("reviewed") is not False: errs.append((cid, "reviewed flag must be false (design gate: review skipped, native review post-launch)"))
    if not isinstance(c.get("reviewed_at"), str): errs.append((cid, "reviewed_at not string"))
    for k in ("title_de","variants","covers","reviewed_by"):
        if not c.get(k) and not (k == "covers" and c.get("kind") == "government"): errs.append((cid, "missing " + k))
    vs = c["variants"]
    if not any(v["cefr_min"] == "A1" for v in vs): errs.append((cid, "no A1 variant"))
    lv = [CEFR.index(v["cefr_min"]) for v in vs]
    if lv != sorted(lv) or len(set(lv)) != len(lv): errs.append((cid, "variants not ascending/unique"))
    for v in vs:
        for k in ("rule_de","mistake_de","hook_de"):
            if not v.get(k): errs.append((cid, f"{v['cefr_min']} missing {k}"))
        if not v.get("table") and len(v.get("examples", [])) < 2: errs.append((cid, f"{v['cefr_min']} needs table or 2 examples"))
        if v.get("table"):
            n = len(v["table"]["headers"])
            if any(len(r) != n for r in v["table"]["rows"]): errs.append((cid, "ragged table"))
        for e in v.get("examples", []):
            if e["de"].count("**") < 2: errs.append((cid, "example without bold: " + e["de"]))
    ids = set()
    for p in c["error_patterns"]:
        if p["id"] in ids: errs.append((cid, "dup pattern " + p["id"]))
        ids.add(p["id"])
        for ph in re.findall(r"\{(\w+)\}", p["note_de"]):
            if ph not in PH: errs.append((cid, p["id"] + " placeholder " + ph))
        for side in ("expected","given"):
            for k, val in p["when"][side].items():
                if k not in FACET_KEYS: errs.append((cid, p["id"] + " facet key " + k))
                if k == "typed" and val not in TYPED: errs.append((cid, p["id"] + " typed " + val))
                if k == "ending" and val not in ENDINGS: errs.append((cid, p["id"] + " ending " + val))
    gov = c.get("kind") == "government"
    if gov and c["covers"]: errs.append((cid, "government card must have covers: []"))
    for x in c.get("see_also", []):
        if x not in CARDS and not any(x == os.path.basename(f)[:-4] for f in glob.glob(os.path.join(D, "rulecards", "*.yml"))): errs.append((cid, "see_also unknown card " + x))
    for pat in c["covers"]:
        hit = [r for r in rcs if fnmatch.fnmatchcase(r, pat)]
        if not hit: errs.append((cid, "cover pattern matches nothing: " + pat))
        for r in hit: cov[r].append(cid)
for r in rcs:
    if len(cov[r]) != 1: errs.append((r, f"covered by {cov[r]}"))
rules = {r["id"]: r for r in m.TAX["rules"]}
for rid, r in rules.items():
    if r["rulecard"] not in CARDS: errs.append((rid, "rulecard missing " + r["rulecard"]))
for cid in CARDS:
    if cid not in rules and CARDS[cid].get("kind") != "government": errs.append((cid, "card without rule"))
print("cards", len(CARDS), "patterns", sum(len(c["error_patterns"]) for c in CARDS.values()), "errors", len(errs))
for e in errs[:40]: print("ERR", e)
sys.exit(1 if errs else 0)
