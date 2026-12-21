import _boot
"""Runs every check for data/grammar/. Exit code 0 only if all hard checks pass.
Usage: python3 script/grammar/validate_all.py   (any working directory)"""
import os, sys, re, glob, subprocess, collections, fnmatch, yaml
import miniinfl as m
D = m.D
LV = ["A1", "A2", "B1", "B2", "C1", "C2"]
errs = []; warns = []; info = []
def E(where, msg): errs.append((where, msg))
def W(where, msg): warns.append((where, msg))

# 1. every YAML parses, has version 1, no bare dates
files = sorted(glob.glob(os.path.join(D, "*.yaml")) + glob.glob(os.path.join(D, "rulecards", "*.yml")))
DATA = {}
for f in files:
    try: d = yaml.safe_load(open(f, encoding="utf-8"))
    except Exception as e: E(os.path.basename(f), f"YAML parse: {e}"); continue
    if d.get("version") != 1: E(os.path.basename(f), "version != 1")
    DATA[os.path.relpath(f, D)] = d
info.append(f"yaml files parsed: {len(DATA)}")
for fn in ("sem_classes.txt", "a1_allowed_words.txt", "grammar_glossary.txt"):
    if not os.path.exists(os.path.join(D, fn)): E(fn, "missing")

# 2. paradigm cells
GN = ["m", "f", "n", "pl"]; CASES = ["nom", "akk", "dat", "gen"]
P = m.PAR
def cell(where, v, allow_none=False):
    if v is None and not allow_none: E(where, "empty cell")
    if v == [] : E(where, "empty list")
n_cells = 0
for t, a in P["articles"].items():
    for c in CASES:
        for g in GN:
            n_cells += 1
            cell(f"articles.{t}.{c}.{g}", a["forms"][c][g], allow_none=(t == "indef" and g == "pl"))
for c in CASES:
    for g in GN:
        for key in ("possessives", "demonstratives"):
            n_cells += 1
            v = P[key]["endings"][c][g]
            if v is None: E(f"{key}.endings.{c}.{g}", "empty cell")
for d, tab in P["adjective"]["declensions"].items():
    for c in CASES:
        for g in GN:
            n_cells += 1; cell(f"adj.{d}.{c}.{g}", tab[c][g])
for dt in ["def", "dem", "indef", "neg", "poss", "none"]:
    if dt not in P["adjective"]["after"]: E("adjective.after", "missing " + dt)
for p, tab in P["pronouns"]["personal"].items():
    for c in CASES: n_cells += 1; cell(f"personal.{p}.{c}", tab.get(c))
for p, tab in P["pronouns"]["reflexive"].items():
    for c in ("akk", "dat"): n_cells += 1; cell(f"reflexive.{p}.{c}", tab.get(c))
for key in ("relative", "demonstrative"):
    for g in GN:
        for c in CASES: n_cells += 1; cell(f"{key}.{g}.{c}", P["pronouns"][key][g].get(c))
for lem, tab in P["pronouns"]["possessive"].items():
    for c in CASES:
        for g in GN: n_cells += 1; cell(f"possessive.{lem}.{c}.{g}", tab[c].get(g))
for lem in [x["lemma"] if isinstance(x, dict) else x for x in P["possessives"]["lemmas"]]:
    if lem not in P["pronouns"]["possessive"]: E("possessive pronouns", "missing " + lem)
info.append(f"paradigm cells checked: {n_cells}")

# 3. sub-validators (taxonomy decision table, lexicon, frames, cards, A1 lists)
def run(script):
    r = subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), script)], capture_output=True, text=True)
    return r.returncode, r.stdout
for script, label in (("validate_tax.py", "taxonomy"), ("validate_lex.py", "lexicon"), ("validate_frames.py", "frames"), ("validate_cards.py", "rulecards"), ("a1check.py", "AC-30 A1 word list"), ("validate_numbers.py", "number reading (section 10)"), ("validate_blocklist.py", "display-name blocklist")):
    rc, out = run(script)
    first = out.strip().splitlines()[0] if out.strip() else ""
    if rc != 0: E(label, "failed: " + " | ".join(out.strip().splitlines()[:6]))
    info.append(f"{label}: {'OK' if rc == 0 else 'FAILED'} ({first})")
    if label == "taxonomy" and re.search(r"uncovered [1-9]|ambiguous [1-9]", out): E(label, out.splitlines()[0])

# 4. seeds from the YAML file (independent of the seed DSL): recompute everything
seeds = DATA["seed_sentences.yaml"]["sentences"]
TOP = DATA["topics.yaml"]; DOM = {d["id"]: d for d in TOP["domains"]}
RCS = {r["code"]: r for r in DATA["taxonomy.yaml"]["rule_contexts"]}
FR = {f["id"] for f in DATA["frames.yaml"]["frames"]}
FRD = {f["id"]: f for f in DATA["frames.yaml"]["frames"]}
NOUNS = set(m.NOUNS); ADJ = set(m.ADJS)
VERBS = {v["id"]: v for v in m.LEX["verbs"]}; PREPS = {p["id"]: p for p in m.LEX["prepositions"]}
LEXICAL = set(NOUNS) | {x["lemma"] for x in m.LEX["nouns"]} | ADJ | {v["lemma"] for v in VERBS.values()} | set(VERBS) | set(PREPS)
banned = [re.compile(b, re.I) for b in TOP["cliche_policy"]["banned_frames"]]
blocked = TOP["blocked_terms"]
seen_ids = set(); sent_answers = collections.defaultdict(set)
cov = collections.Counter(); cov_frames = collections.defaultdict(set); lv_cov = collections.Counter(); dom_cov = collections.Counter()
for s in seeds:
    sid = s["id"]
    if sid in seen_ids: E(sid, "duplicate id")
    seen_ids.add(sid)
    if s["sentence"].count("___") != 1: E(sid, "gap count")
    try: variants, facs, chips = m.inflect(s["gap"])
    except Exception as e: E(sid, f"engine: {e}"); continue
    if set(variants) != set(s["answers"]): E(sid, f"answers {s['answers']} != engine {variants}")
    if s["answers"][0] != variants[0]: W(sid, "first answer differs from engine's preferred variant")
    rcs = []
    for f in facs:
        r = m.resolve(f)
        if len(r) != 1: E(sid, f"facet {f} -> {r}")
        elif r[0] not in rcs: rcs.append(r[0])
    if set(rcs) != set(s["rc"]): E(sid, f"rc {s['rc']} != derived {rcs}")
    if s["primary"] not in s["rc"]: E(sid, "primary not in rc")
    for r in s["rc"]:
        if r not in RCS: E(sid, "unknown rc " + r)
    if s["gap"]["type"] == "pron" and not s.get("chips"): E(sid, "pronoun without chips")
    # A-37: determiner / pronoun chip = nominative singular citation form of the noun's (antecedent's) gender
    if s["gap"]["type"] == "np" and s["gap"]["det"]["type"] != "none":
        _g = m.NOUNS[s["gap"]["noun"]]["gender"]; _want = m.det_chip(s["gap"]["det"], _g, s["gap"].get("number") == "pl")
        if chips[0] != _want: E(sid, f"engine determiner chip {chips[0]} != nominative singular {_want} (gender {_g})")
        if s.get("chips") and _want not in s["chips"]: E(sid, f"determiner chip must be {_want} (gender {_g}), got {s['chips']}")
    if s["gap"]["type"] == "pron" and s["gap"]["pron_type"] in ("relative", "demonstrative") and s.get("chips") != [{"m": "der", "f": "die", "n": "das", "pl": "die"}[s["gap"]["gn"]]]:
        E(sid, f"pronoun chip {s.get('chips')} is not the nominative form of gn {s['gap']['gn']}")
    # A-38: personal / reflexive pronoun chip = nominative personal pronoun of the answer's own person, never an oblique or reflexive form
    if s["gap"]["type"] == "pron" and s["gap"]["pron_type"] in ("personal", "reflexive"):
        _NOMS = {"ich", "du", "er", "sie", "es", "wir", "ihr", "Sie"}
        _c = s.get("chips") or []
        if len(_c) != 1: E(sid, f"pronoun gap needs exactly one chip, got {_c}")
        elif _c[0] not in _NOMS: E(sid, f"{s['gap']['pron_type']} chip {_c[0]!r} is not a nominative personal pronoun")
        else:
            _pers = m.PAR["pronouns"]["personal"]; _ans = s["answers"][0]
            _tab = m.PAR["pronouns"][s["gap"]["pron_type"]]
            _fit = [k for k, v in _tab.items() if _ans in (v.get(s["gap"]["case"]) if isinstance(v.get(s["gap"]["case"]), list) else [v.get(s["gap"]["case"])])]
            if _c[0] != _pers[s["gap"]["person"]]["nom"]: E(sid, f"chip {_c[0]} is not the nominative of person {s['gap']['person']}")
            if _c[0] not in {_pers[k]["nom"] for k in _fit}: E(sid, f"chip {_c[0]} does not match the person of answer {_ans!r}")
            if s["gap"]["pron_type"] == "reflexive" and _c[0] in ("mich", "dich", "sich", "uns", "euch", "mir", "dir"): E(sid, "reflexive chip is a reflexive form")
    if s.get("chips") and sorted(s["chips"]) != sorted(chips): E(sid, f"chips {s['chips']} != engine {chips}")
    if s["domain"] not in DOM: E(sid, "unknown domain")
    else: dom_cov[s["domain"]] += 1
    if s["register"] not in TOP["registers"]: E(sid, "register")
    need = max(LV.index(RCS[r]["cefr"]) for r in s["rc"] if r in RCS)
    if LV.index(s["cefr"]) < need: E(sid, f"seed cefr {s['cefr']} below rc cefr {LV[need]}")
    for l in s.get("lemmas", []):
        if l not in LEXICAL and not re.match(r"^[A-Za-zÄÖÜäöüß-]+$", l): E(sid, "lemma syntax " + l)
    tr = s["trigger"]
    if tr["kind"] == "verb" and tr["id"] not in VERBS: E(sid, "verb id " + tr["id"])
    if tr["kind"] == "prep" and tr["id"] not in PREPS: E(sid, "prep id " + tr["id"])
    tr = s.get("trigger", {})
    if tr.get("kind") == "prep" and next((p_ for p_ in m.LEX["prepositions"] if p_["id"] == tr["id"]), {}).get("two_way"):
        # two-way preposition: the case is only unambiguous with a direction (Wo?/Wohin? in the sentence, or a case-locked frame)
        fr_ = FRD.get(s.get("frame"))
        before = re.findall(r"\w+", s["sentence"].split("___")[0].lower())
        if not (fr_ and (fr_.get("case_locked") or fr_.get("direction"))) and "wo" not in before and "wohin" not in before:
            E(sid, "two-way preposition without direction (Ambiguity validator would reject it)")
    if "frame" not in s: E(sid, "seed without frame (section 10.4)")
    elif s["frame"] not in FR and s["frame"] != sid: E(sid, "unknown frame " + s["frame"])
    full = s["sentence"].replace("___", variants[0]).lower()
    for b in banned:
        if b.search(full): E(sid, "banned frame " + b.pattern)
    for bt in blocked:
        if bt in full: E(sid, "blocked term " + bt)
    sent_answers[s["sentence"]].add(tuple(sorted(s["answers"])) + tuple(sorted(s["chips"] or [])))
    for r in s["rc"]: cov[r] += 1; cov_frames[r].add(s.get("frame", sid))
    lv_cov[s["cefr"]] += 1
for sent, ans in sent_answers.items():
    pass
for s in yaml.safe_load(open(os.path.join(D, "verb_seeds.yaml"), encoding="utf-8"))["sentences"] + yaml.safe_load(open(os.path.join(D, "order_seeds.yaml"), encoding="utf-8"))["sentences"] + yaml.safe_load(open(os.path.join(D, "prep_seeds.yaml"), encoding="utf-8"))["sentences"]:   # the verb drill is seed-only; the Ruby engine recomputes these (grammar:check)
    for r in s["rc"]: cov[r] += 1; cov_frames[r].add(s["frame"])
active = [c for c, r in RCS.items() if r.get("active", True) is not False]
thin = [c for c in active if len(cov_frames[c]) < 2]
for c in thin: E(c, f"fewer than 2 seeds with different frames ({cov[c]})")
for lv in LV:
    if lv_cov[lv] < 20: E("coverage", f"level {lv} has only {lv_cov[lv]} seeds")
work = sum(1 for s in seeds if DOM[s["domain"]]["work_related"]) / len(seeds)
if work < TOP["work_share_target"]: E("coverage", f"work share {work:.2f} < target {TOP['work_share_target']}")
unused = [d for d in DOM if dom_cov[d] == 0]
if unused: W("coverage", "domains without seeds: " + ", ".join(unused))
biggest = max(dom_cov.values()) / len(seeds)
if biggest > 0.12: W("coverage", f"one domain has {biggest:.2f} of all seeds")
if len(seeds) < 400: E("coverage", f"only {len(seeds)} seeds (< 400)")
clich = set(TOP["cliche_policy"]["lemmas"])
cl_seeds = [s["id"] for s in seeds if any(w in clich for w in re.findall(r"[A-Za-zÄÖÜäöüß]+", s["sentence"]) + list(s["chips"] or []))]
if len(cl_seeds) / len(seeds) > TOP["cliche_policy"]["max_share"]: E("cliche", f"{len(cl_seeds)} seeds with cliche lemmas")
info.append(f"seeds {len(seeds)}; levels {dict(sorted(lv_cov.items()))}; work share {work:.3f}; domains used {len(DOM) - len(unused)}/{len(DOM)}; cliche seeds {len(cl_seeds)}")

# 5. frames x cross refs to topics, lexicon x domains
for l in m.LEX["nouns"]:
    for d in l["domains"]:
        if d not in DOM: E("lexicon", f"{l['lemma']}: unknown domain {d}")
sem_ok = {x.split("#")[0].strip() for x in open(os.path.join(D, "sem_classes.txt"), encoding="utf-8") if x.split("#")[0].strip()}
for l in m.LEX["nouns"]:
    for s in l["sem"]:
        if s not in sem_ok: E("lexicon", f"{l['lemma']}: unknown sem {s}")
for f in DATA["frames.yaml"]["frames"]:
    sems = f["gap"].get("noun_sem", [])
    for s in sems:
        if s not in sem_ok: E(f["id"], "unknown noun_sem " + s)

# 5b. case government (docs/data-formats.md section 5a): every trigger of seeds and frames resolves to a government card
GOV = DATA["government.yaml"]
GCARDS = {cid for cid, c in ((c["id"], c) for k, c in DATA.items() if k.startswith("rulecards/")) if c.get("kind") == "government"}
for key, cid in GOV["cards"].items():
    if cid not in GCARDS: E("government", f"card {cid} ({key}) is not a card with kind: government")
for key in list(GOV["by_case"].values()) + list(GOV["overrides"].values()):
    if key not in GOV["cards"]: E("government", "unknown card key " + key)
def gov_card(kind, tid, case):
    key = GOV["overrides"].get(f"{kind}:{tid}")
    if key is None and kind == "verb" and tid in VERBS:
        g = [x["case"] for x in VERBS[tid]["governs"]]
        both = "dat" in g and "akk" in g
        key = {"nom": "erkennen", "gen": "verb_gen"}.get(case)
        if case == "akk": key = "verb_dat_akk" if both else "verb_akk"
        if case == "dat": key = "verb_dat_akk" if both or "dat" not in g else "verb_dat"
    elif key is None and kind == "prep" and tid in PREPS:
        p_ = PREPS[tid]
        key = "prep_wechsel" if p_.get("two_way") else {"akk": "prep_akk", "dat": "prep_dat", "gen": "prep_gen"}.get(p_["governs"][0])
    if key is None: key = GOV["by_case"].get(case)
    return GOV["cards"].get(key)
gov_use = collections.Counter()
for item in [(s["id"], s["trigger"], s["gap"]["case"]) for s in seeds] + [(f["id"], f["trigger"], f["gap"]["case"]) for f in DATA["frames.yaml"]["frames"]]:
    got = gov_card(item[1]["kind"], item[1]["id"], item[2])
    if got not in GCARDS: E(item[0], f"trigger {item[1]['kind']}:{item[1]['id']} ({item[2]}) resolves to no government card")
    else: gov_use[got] += 1
for cid, c in ((c["id"], c) for k, c in DATA.items() if k.startswith("rulecards/") and c.get("kind") == "government"):
    lex = c.get("lex") or {}
    for vid in lex.get("verbs", []):
        if vid not in VERBS: E(cid, "lex verb not in lexicon: " + vid)
        elif lex.get("case") and lex["case"] not in [g["case"] for g in VERBS[vid]["governs"]]: E(cid, f"lex verb {vid} does not govern {lex['case']}")
    for pid in lex.get("preps", []):
        if pid not in PREPS: E(cid, "lex prep not in lexicon: " + pid)
        elif lex.get("case") and lex["case"] not in PREPS[pid]["governs"]: E(cid, f"lex prep {pid} does not govern {lex['case']}")
    if c.get("covers"): E(cid, "government card must have covers: []")
info.append("government cards: " + ", ".join(f"{k} {v}" for k, v in sorted(gov_use.items())))


# 5c. real-life layer (owner decision 2026-10): colloquial register in STANDARD spelling, regional words tagged
DIALECT = set("ick dit det wat watt dat jeht jibt jut juut nüscht nischt nich isch hamse kannste haste biste willste kriegste machste sachma hömma ey nä wa gell ned nit net bissel iss unn mer ens kütt maache dä jeck".split())
DIALECT_RE = re.compile(r"(?<![\wÄÖÜäöüß])(" + "|".join(sorted(map(re.escape, DIALECT), key=len, reverse=True)) + r")(?![\wÄÖÜäöüß])", re.I)
APOS_RE = re.compile(r"[A-Za-zÄÖÜäöüß]['’`][A-Za-zÄÖÜäöüß]|[A-Za-zÄÖÜäöüß]['’`](?![A-Za-zÄÖÜäöüß])|(?<![A-Za-zÄÖÜäöüß])['’`][A-Za-zÄÖÜäöüß]")
def dialect_check(where, text):
    if not isinstance(text, str): return
    mt = DIALECT_RE.search(text)
    if mt: E(where, f"dialect spelling '{mt.group(0)}' (standard Hochdeutsch spelling only, see regional.yaml): {text[:70]}")
    if APOS_RE.search(text): E(where, f"apostrophe contraction (not standard spelling): {text[:70]}")
def walk_strings(x):
    if isinstance(x, str): yield x
    elif isinstance(x, dict):
        for v in x.values(): yield from walk_strings(v)
    elif isinstance(x, (list, tuple)):
        for v in x: yield from walk_strings(v)
for s_ in seeds:
    for t in [s_["sentence"]] + list(s_["answers"]) + [s_.get("notes")]: dialect_check(s_["id"], t)
for f_ in DATA["frames.yaml"]["frames"]:
    for t in walk_strings([f_["text"], f_.get("slots", {})]): dialect_check(f_["id"], t)
for l_ in m.LEX["nouns"] + m.LEX["adjectives"]:
    for t in [l_["lemma"], l_.get("plural")]: dialect_check("lexicon:" + l_["lemma"], t)
REG = DATA["regional.yaml"]["entries"]
REGW = {e["word"] for e in REG}
for e in REG:
    if e["register"] not in ("informal", "neutral"): E("regional", f"{e['word']}: register {e['register']}")
    for k in ("word", "region", "meaning_de"):
        if not e.get(k): E("regional", f"{e['word']}: missing {k}")
    dialect_check("regional:" + e["word"], e["word"]); dialect_check("regional:" + e["word"], e["meaning_de"])
# regional words that are lexicon nouns must carry the register; informal-only nouns of the city/region domains must be listed
LEXN = {l_["lemma"]: l_ for l_ in m.LEX["nouns"]}
for e in REG:
    n_ = LEXN.get(e["word"])
    if n_ is not None and e["register"] == "informal" and "informal" not in n_["register"]: E("regional", f"{e['word']}: lexicon register lacks informal")
for l_ in m.LEX["nouns"]:
    if set(l_["domains"]) & {"berlin", "koeln", "regionen"} and l_["register"] == ["informal"] and l_["lemma"] not in REGW:
        E("regional", f"{l_['lemma']}: informal-only noun of a city/region domain is not tagged in regional.yaml")
# a seed or frame that uses an informal regional word must not be formal; the use count is reported
reg_use = collections.Counter()
for s_ in seeds:
    for w in re.findall(r"[A-Za-zÄÖÜäöüß]+", s_["sentence"]) + list(s_["answers"]) + list(s_["chips"] or []):
        if w in REGW:
            reg_use["seeds"] += 1
            if s_["register"] == "formal": E(s_["id"], f"regional word {w} in a formal seed")
            break
info.append(f"regional words {len(REG)}; seeds with a regional word {reg_use['seeds']}; dialect deny-list ok")

# 7. plural naturalness (docs/data-formats.md section 13): every noun tagged, low nouns never in a plural gap without an explicit plural cue
import pluralcue as _pc
AFF = {(l_.get("id") or l_["lemma"]): l_.get("plural_affinity") for l_ in m.LEX["nouns"]}
for k_, v_ in AFF.items():
    if v_ not in ("high", "normal", "low"): E("plural_affinity", f"{k_}: {v_!r}")
for s_ in seeds:
    g_ = s_["gap"]
    if g_["type"] == "np" and g_["number"] == "pl" and AFF.get(g_["noun"]) == "low" and not _pc.explicit(s_["sentence"]):
        E(s_["id"], f"plural of low-affinity noun {g_['noun']} without numeral/quantifier: {s_['sentence']}")
for f_ in DATA["frames.yaml"]["frames"]:
    g_ = f_["gap"]
    if g_["type"] == "np" and g_["number"] == "pl" and not _pc.explicit(re.sub(r"\{\w+\}", "{}", f_["text"])):
        bad_ = [x for x in g_.get("nouns", []) if AFF.get(x) == "low"]
        if bad_: E(f_["id"], f"plural frame without plural cue lists low-affinity nouns {bad_}")
for c_ in DATA["plural_cue_cases.yaml"]["cases"]:
    if _pc.explicit(c_["sentence"]) != c_["cue"]: E("plural_cue_cases", f"{c_['sentence']}: {_pc.explicit(c_['sentence'])!r} != {c_['cue']!r}")
cnt_ = collections.Counter(AFF.values())
info.append(f"plural_affinity: high {cnt_['high']}, normal {cnt_['normal']}, low {cnt_['low']}")

# 6. cards x taxonomy: rule.rulecard resolves (checked in validate_cards); every card A1 variant present
print("== validate_all ==")
for i in info: print("  ", i)
print(f"errors: {len(errs)}   warnings: {len(warns)}")
for e in errs[:60]: print("ERR ", e)
for w in warns[:30]: print("WARN", w)
sys.exit(1 if errs else 0)
