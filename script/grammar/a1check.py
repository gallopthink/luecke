import _boot
import yaml, glob, os, re, sys, collections
import miniinfl as m
D = m.D
def tokens(s):
    s = re.sub(r"\{\w+\}", " ", s).replace("**", " ")
    s = re.sub(r"(?<![\wÄÖÜäöüß])-[a-zäöüß]+", " ", s)
    return re.findall(r"[A-Za-zÄÖÜäöüß][A-Za-zÄÖÜäöüß0-9-]*", s)
def sentences(s):
    s = re.sub(r"\{\w+\}", "X", s).replace("**", "")
    return [p for p in re.split(r"(?<=[.!?])\s+", s.strip()) if p]
def a1_texts():
    """yield (source, text, check_sentence_length)"""
    for f in sorted(glob.glob(os.path.join(D, "rulecards", "*.yml"))):
        c = yaml.safe_load(open(f, encoding="utf-8"))
        a1 = [v for v in c["variants"] if v["cefr_min"] == "A1"]
        for v in a1:
            for k in ("rule_de", "mistake_de", "hook_de"): yield (c["id"] + ":" + k, v[k], True)
            for i, e in enumerate(v.get("examples", [])): yield (c["id"] + ":ex" + str(i), e["de"], True)
            if v.get("table"):
                for row in [v["table"]["headers"]] + v["table"]["rows"]:
                    for cell in row: yield (c["id"] + ":table", cell, False)
        for p in c["error_patterns"]: yield (c["id"] + ":" + p["id"], p["note_de"], True)
    seeds = yaml.safe_load(open(os.path.join(D, "seed_sentences.yaml"), encoding="utf-8"))["sentences"]
    for s in seeds:
        if s["cefr"] == "A1":
            yield (s["id"] + ":trigger", s["trigger"]["text_de"], True)
            if s.get("notes"): yield (s["id"] + ":notes", s["notes"], True)
    # frames/triggers used by A1 frames
    fr = yaml.safe_load(open(os.path.join(D, "frames.yaml"), encoding="utf-8"))["frames"]
    for f in fr:
        if f["cefr"] == "A1": yield (f["id"] + ":trigger", f["trigger"]["text_de"], True)
def allowed():
    a = set()
    for fn in ("a1_allowed_words.txt", "grammar_glossary.txt"):
        p = os.path.join(D, fn)
        if os.path.exists(p):
            for line in open(p, encoding="utf-8"):
                line = line.split("#")[0].strip()
                if line: a.add(line.lower())
    return a
if __name__ == "__main__":
    A = allowed(); missing = collections.defaultdict(set); toolong = []
    for src, text, chk in a1_texts():
        chk_text = re.sub(r"„[^“]*“", " ", text) if src.endswith(":trigger") else text
        if src.endswith(":mistake_de"): chk_text = re.sub(r"Fehler:(.*?)Richtig:", " Fehler: ", chk_text, flags=re.S)
        for t in tokens(chk_text):
            if t.lower() not in A: missing[t.lower()].add(src.split(":")[0])
        if chk:
            for sent in sentences(text):
                n = len(tokens(sent))
                if n > 15: toolong.append((src, n, sent))
    print("missing", len(missing), "too long", len(toolong))
    for w in sorted(missing): print("  ", w, sorted(missing[w])[:3])
    for t in toolong: print("LONG", t)
    sys.exit(1 if missing or toolong else 0)
