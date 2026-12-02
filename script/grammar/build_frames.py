import _boot
import sys, re, yaml, collections, itertools
sys.path.insert(0, "src")
import yamlout as y, miniinfl as m
import frames_src as fs
import frames_np as fnp
import frames_life as fl
fl.run()
try:
    import frames_pron2 as fp2
    EXTRA = fp2.G
except ImportError:
    EXTRA = []
CASEORD = {"nom": 0, "akk": 1, "dat": 2, "gen": 3}
npf = sorted(fnp.FN, key=lambda f: (CASEORD[f["gap"]["case"]], f["id"]))
pron = [f for f in fs.F if f["gap"]["type"] == "pron"] + EXTRA
for f in pron:
    f["number_cue"] = {"kind": "fixed"}
    # canonical key order: id, text, slots, gap, number_cue, trigger, ...
def order(f):
    keys = ["id", "text", "slots", "gap", "number_cue", "trigger", "cefr", "domains", "register", "case_locked", "direction"]
    return {k: f[k] for k in keys if k in f}
F = [order(f) for f in npf] + [order(f) for f in pron]
import seedlib as _sl
for f in F: f["trigger"] = dict(f["trigger"], text_de=_sl.a1_wording(_sl.norm_text(f["trigger"]["text_de"]), f["cefr"]))   # general rule first ("„X“ verlangt den Dativ.")
import rel_why as _rw
for f in F:
    if f["trigger"].get("id") == "relativsatz":
        t = _rw.why_text(f["id"], f["text"])
        if t: f["trigger"] = dict(f["trigger"], text_de=t)
# "Das Kind ... überraschen wir es": the accusative es for a child sounds wrong, so an accusative frame leaves the 3sg_n cell out when its context sentence
# is about a child; ihn/sie with a named person cover it. The dative ("ihm") stays (owner, 2026-10).
for f in F:
    pre = (f.get("slots") or {}).get("pre")
    if f["gap"]["type"] == "pron" and f["gap"].get("case") == "akk" and isinstance(pre, dict) and re.search(r"\bDas (Kind|Mädchen|Baby)\b", str(pre.get("3sg_n"))):
        f["slots"] = dict(f["slots"], pre={k: v for k, v in pre.items() if k != "3sg_n"})
        f["gap"] = dict(f["gap"], person=[x for x in f["gap"]["person"] if x != "3sg_n"])
# "Warum dieser Kasus?" names the word that decides the case in THIS sentence: never "Nach der Präposition (oder dem Verb)".
_DATP = {"mit", "von", "bei", "zu", "aus", "nach", "seit", "gegenüber", "außer"}
_WECHSEL = {"an", "auf", "in", "neben", "über", "unter", "vor", "hinter", "zwischen"}
for f in F:
    t = f["trigger"].get("text_de", "")
    if f["trigger"].get("id") == "genitivattribut":
        # name the noun the genitive belongs to (Content::GenitiveReason): never "die Lücke", never "wessen"
        w = f["text"].split("___")[0].split()
        head = w[-1].strip(".,;:!?") if w else ""
        if head[:1].isupper() and "{" not in head:
            f["trigger"] = dict(f["trigger"], text_de=f"„{head}“ – von wem oder wovon? Das Nomen, das „{head}“ genauer bestimmt, steht im Genitiv.")
        continue
    if not t.startswith("Nach der Präposition"): continue
    before = f["text"].split("___")[0].split()
    word = before[-1].lower() if before else ""
    verb = f["id"].split(".")[2] if f["id"].count(".") >= 2 else ""
    rest = t.split(". ", 1)[1] if ". " in t else ""
    if word in _DATP: head = f"„{word}“ verlangt den Dativ."
    elif word in _WECHSEL: head = f"„{verb} {word}“ verlangt den Dativ."
    else: head = f"„{verb}“ verlangt den Dativ."
    f["trigger"] = dict(f["trigger"], text_de=(head + " " + rest).strip())
for f in F: f["text"] = re.sub(r"___\s+([.,!?;:])", r"___\1", f["text"])   # kein Leerzeichen zwischen Lücke und Satzzeichen
# plural naturalness: a plural frame whose text carries no explicit plural cue (numeral/quantifier) takes no low plural_affinity noun
import pluralcue as _pc, plural_affinity as _pa
_AFF = {(n.get("id") or n["lemma"]): n.get("plural_affinity") for n in m.LEX["nouns"]}
PRUNED = 0
for f in F:
    g = f["gap"]
    if g.get("type") == "np" and g.get("number") == "pl" and "nouns" in g and _pc.explicit(re.sub(r"\{\w+\}", "{}", f["text"])) is None:
        keep = [x for x in g["nouns"] if _AFF.get(x) != "low"]
        if len(keep) < 5: print("SMALL", f["id"], f["text"], keep, "was", g["nouns"])
        PRUNED += len(g["nouns"]) - len(keep); g["nouns"] = keep
# No tail clauses (", der schon lange im Team arbeitet,"): their only job was to force singular/plural, and every noun-phrase gap now shows its number
# as a label under the gap. The owner found them pointless (2026-11-30), so the number cue of these frames is the label.
for f in F:
    sl = f.get("slots") or {}
    if "tail" in sl:
        f["text"] = f["text"].replace("{tail}", "")
        rest = {k: v for k, v in sl.items() if k != "tail"}
        if rest: f["slots"] = rest
        else: f.pop("slots")
        if f["number_cue"].get("slot") == "tail":
            f["number_cue"] = {"kind": "label", "forces": f["gap"]["number"]}
F = [order(f) for f in F]
ids = [f["id"] for f in F]
assert len(ids) == len(set(ids)), [i for i, c in collections.Counter(ids).items() if c > 1]
OUT = "../../data/grammar/frames.yaml"
lines = ["version: 1", "frames:"]
for f in F:
    lines.append(y.record(f))
open(OUT, "w", encoding="utf-8").write("\n".join(lines) + "\n")
d = yaml.safe_load(open(OUT, encoding="utf-8"))
assert len(d["frames"]) == len(F)
for a, b in zip(d["frames"], F):
    assert a == b, a["id"]
# Tail clauses with the semantic classes they suit: the mock generator (Content::Plausibility) and the validators choose per NOUN, not per gender.
GENERIC = {"sehr gut", "uns allen bekannt", "für uns neu", "uns bekannt", "schon lange bekannt"}
tails = ["version: 1", "# Generated by build_frames.py from frames_np.BANK and frames_life.LIFE_BANK. sems: null = any noun. generic: true = bland filler that mock sentences avoid. life_sems: classes for which the real-life bank (frames_life) also uses the clause (optional).", "tails:"]
merged = {}
order = []
for lv, pre, vs, vp, ok in fnp.BANK:
    merged[(pre, vs)] = {"cefr": lv, "vp": vp, "sems": None if ok is None else set(ok), "life": set()}
    order.append((pre, vs))
for lv, pre, vs, vp, ok, tone in fl.LIFE_BANK:
    k = (pre, vs)
    if k not in merged:
        merged[k] = {"cefr": lv, "vp": vp, "sems": set(), "life": set()}
        order.append(k)
    m = merged[k]
    if m["sems"] is not None:
        if ok is None: m["sems"] = None
        else: m["sems"] |= set(ok)
    if ok is not None: m["life"] |= set(ok)
    if m["cefr"] > lv: m["cefr"] = lv
for k in order:
    m = merged[k]; pre, vs = k
    sems = "null" if m["sems"] is None else "[" + ", ".join(sorted(m["sems"])) + "]"
    life = f', life_sems: [{", ".join(sorted(m["life"]))}]' if m["life"] else ""
    tails.append(f'  - {{cefr: {m["cefr"]}, pre: "{pre}", verb_sg: {vs}, verb_pl: {m["vp"]}, sems: {sems}, generic: {"true" if pre in GENERIC else "false"}{life}}}')
open("../../data/grammar/tail_clauses.yaml", "w", encoding="utf-8").write("\n".join(tails) + "\n")
print("frames written", len(F), "np", len(npf), "pron", len(pron), "low nouns pruned from plural pools", PRUNED)
for p in fnp.PROBLEMS: print("  note:", p)
