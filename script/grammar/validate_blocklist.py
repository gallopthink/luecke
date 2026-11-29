import _boot
"""blocklist_de.txt: format and false-positive check against our own vocabulary (nouns, adjectives, verbs, seed words)."""
import os, re, sys, yaml
import miniinfl as m
D = m.D
def norm(s):
    s = s.lower().replace("ä", "a").replace("ö", "o").replace("ü", "u").replace("ß", "ss")
    s = s.translate(str.maketrans("013457", "oieast"))
    return re.sub(r"[^a-z]", "", s)
errs = []; entries = []; cat = {}; cur = "b"
for i, line in enumerate(open(os.path.join(D, "blocklist_de.txt"), encoding="utf-8"), 1):
    mm = re.match(r"^# \[(\w)\]", line)
    if mm: cur = mm.group(1)
    t = line.split("#")[0].strip() if not line.startswith("#") else ""
    if not t: continue
    whole = t.startswith("=")
    w = t[1:] if whole else t
    if w != w.lower(): errs.append((i, f"not lower-case: {t}"))
    if norm(w) != w: errs.append((i, f"entry is not in normalised form: {t} -> {norm(w)}"))
    if len(w) < 4 and not whole: errs.append((i, f"short entry needs '=': {t}"))
    entries.append((whole, w)); cat[(whole, w)] = cur
if len(entries) != len({e for e in entries}): errs.append((0, "duplicate entries"))
words = set()
for n in m.LEX["nouns"]: words.add(n["lemma"]); words.update([n.get("plural") or ""])
for a in m.LEX["adjectives"]: words.add(a["lemma"])
for v in m.LEX["verbs"]: words.add(v["lemma"])
seeds = yaml.safe_load(open(os.path.join(D, "seed_sentences.yaml"), encoding="utf-8"))["sentences"]
for s in seeds: words.update(re.findall(r"[A-Za-zÄÖÜäöüß]+", s["sentence"]))
nw = {norm(w) for w in words if w}
for whole, w in entries:
    if cat[(whole, w)] == "r" and not (whole and w in ("lucke", "luecke")): continue   # reserved names may coincide with vocabulary (support, team, ...)
    for x in nw:
        if (whole and x == w) or (not whole and w in x): errs.append((0, f"entry {'=' if whole else ''}{w} hits vocabulary word {x}")); break
print(f"blocklist: {len(entries)} entries ({sum(1 for w, _ in entries if w)} whole-word), vocabulary words checked {len(nw)}, errors {len(errs)}")
for e in errs[:20]: print("ERR", e)
sys.exit(1 if errs else 0)
