import _boot
import re, glob, os
SEM = dict(per="person", rol="role", org="organisation", obj="object", dev="device", sw="software", doc="document",
           msg="message", evt="event", plc="place", veh="vehicle", food="food", body="body", nat="nature", mon="money",
           tim="time", abs="abstract", srv="service", prc="process", ani="animal", fee="feeling", con="conflict")
REG = dict(i="informal", n="neutral", f="formal")
VOW = {"a": "ä", "o": "ö", "u": "ü", "A": "Ä", "O": "Ö", "U": "Ü"}

def umlaut(w):
    """apply umlaut to last umlautable vowel (au -> äu)"""
    for i in range(len(w) - 1, -1, -1):
        c = w[i]
        if c in VOW:
            if c == "u" and i > 0 and w[i-1] in "aA": # au
                return w[:i-1] + ("Ä" if w[i-1]=="A" else "ä") + "u" + w[i+1:]
            return w[:i] + VOW[c] + w[i+1:]
    return w

def classify(lemma, pl):
    if pl is None: return None
    if pl == lemma: return "zero"
    if pl == umlaut(lemma) and pl != lemma: return "umlaut"
    if pl == lemma + "e": return "e"
    if pl == umlaut(lemma) + "e": return "umlaut_e"
    if lemma.endswith("nis") and pl == lemma + "se": return "e"
    if lemma.endswith("s") and pl == lemma + "se": return "e"   # Bus -> Busse
    if pl == lemma + "er": return "er"
    if pl == umlaut(lemma) + "er": return "umlaut_er"
    if lemma.endswith("in") and pl == lemma + "nen": return "nen"
    if pl == lemma + "s": return "s"
    if pl == lemma + "n" and lemma[-1] in "eE" or (pl == lemma + "n" and lemma.endswith(("el","er","ar"))): return "n"
    if pl == lemma + "en": return "en"
    if pl == lemma + "n": return "n"
    return "irregular"

SIB = ("s", "ß", "x", "z")
def auto_gen(lemma, g):
    if g == "f": return [lemma]
    if lemma.endswith("nis"): return [lemma + "ses"]
    if lemma.endswith(("sch", "tz", "ss")) or lemma[-1] in SIB: return [lemma + "es"]
    if lemma.endswith(("el", "er", "en", "chen", "lein", "ment", "ing", "um", "o", "a", "i", "u", "y", "é", "ie", "ee")):
        return [lemma + "s"]
    return None

def parse(path_glob):
    out = []
    dom = []; reg = []
    for p in sorted(glob.glob(path_glob)):
        for ln, line in enumerate(open(p, encoding="utf-8"), 1):
            line = line.rstrip("\n")
            if not line.strip() or line.startswith("#") and not line.startswith("##"): continue
            if line.startswith("##"):
                d = re.search(r"d=(\S+)", line); r = re.search(r"r=(\S+)", line)
                dom = d.group(1).split(",") if d else dom
                reg = [REG[c] for c in r.group(1)] if r else reg
                continue
            t = line.split()
            lemma, g, pl, cefr, sem = t[:5]
            e = dict(lemma=lemma, gender=g, cefr=cefr, sem=[SEM[s] for s in sem.split(",")],
                     domains=list(dom), register=list(reg), n_decl=False, src=f"{os.path.basename(p)}:{ln}")
            gen = None; idv = None
            for tok in t[5:]:
                if tok.startswith("d="): e["domains"] = tok[2:].split(",")
                elif tok.startswith("gen="): gen = tok[4:].split("|")
                elif tok.startswith("r="): e["register"] = [REG[c] for c in tok[2:]]
                elif tok.startswith("id="): idv = tok[3:]
                elif tok == "N": e["n_decl"] = True
                else: raise SystemExit(f"{p}:{ln}: bad token {tok}")
            e["plural"] = None if pl == "-" else pl
            e["singular_only"] = pl == "-"
            e["plural_class"] = classify(lemma, e["plural"])
            e["gen_sg"] = gen
            e["id"] = idv or lemma
            import plural_affinity
            e["plural_affinity"] = plural_affinity.affinity(e)
            out.append(e)
    return out
