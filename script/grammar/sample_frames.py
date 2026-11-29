import _boot
"""Renders sample sentences from frames.yaml (np frames: concrete noun, determiner, adjectives and the gender-matched tail) for human review.
Usage: python3 sample_frames.py [seed] [frame-id-prefix]"""
import yaml, random, sys, miniinfl as m
random.seed(int(sys.argv[1]) if len(sys.argv) > 1 else 1)
PREFIX = sys.argv[2] if len(sys.argv) > 2 else ""
FR = yaml.safe_load(open("../../data/grammar/frames.yaml", encoding="utf-8"))["frames"]
NOUNS = {(n.get("id") or n["lemma"]): n for n in m.LEX["nouns"]}
ADJ = [a for a in m.LEX["adjectives"] if a["cefr"] <= "B1" and not a.get("stem") and not a["lemma"].endswith("e")]
for f in FR:
    g = f["gap"]
    if g["type"] != "np" or not f["id"].startswith(PREFIX): continue
    out = []
    for _ in range(40):
        if len(out) >= 3: break
        n = NOUNS[random.choice(g["nouns"])]; num = g["number"]; dt = random.choice(g["det"]); ac = random.choice(g["adj_count"])
        det = {"type": dt} if dt not in ("poss", "dem") else {"type": dt, "lemma": "mein" if dt == "poss" else ("alle" if num == "pl" else "dieser")}
        pool = [a["lemma"] for a in ADJ if "any" in a["sem_fit"] or set(a["sem_fit"]) & set(n["sem"])]
        adjs = random.sample(pool, min(ac, len(pool)))
        if len(adjs) < ac: continue
        try: v, _, _ = m.inflect(dict(type="np", case=g["case"], number=num, det=det, adj=adjs, noun=n.get("id") or n["lemma"]))
        except ValueError: continue
        t = f["text"]
        gn = n["gender"] if num == "sg" else "pl"
        for k, x in f.get("slots", {}).items(): t = t.replace("{" + k + "}", random.choice(x[gn]) if isinstance(x, dict) else x[0])
        out.append(t.replace("___", "[" + v[0] + "]"))
    print(f["id"]); [print("   ", o) for o in out]
