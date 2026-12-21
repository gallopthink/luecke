import _boot
import sys, re, importlib, glob, os; sys.path.insert(0,'.')
import miniinfl as m, seedlib, yaml, itertools
from collections import Counter, defaultdict
LV="A1 A2 B1 B2 C1 C2".split()
def lvi(x): return LV.index(x)
CASES=["nom","akk","dat","gen"]
def build_forms():
    idx={}  # surface -> list of (kind, lemma, cefr)
    def add(w,k,l,c): idx.setdefault(w,[]).append((k,l,c))
    for n in m.LEX["nouns"]:
        L=n["lemma"]; i=n.get("id") or L; c=n["cefr"]
        forms={L}
        if n.get("plural"): forms.add(n["plural"]); forms.add(n["plural"]+("" if n["plural"].endswith(("n","s")) else "n"))
        forms|=set(n["gen_sg"])
        if n["n_decl"]: forms.add(m.noun_forms(n,"akk","sg")[0][0])
        for f in forms: add(f,"noun",i,c)
    for a in m.LEX["adjectives"]:
        st=m.adj_stem(a["lemma"]); 
        for e in ["","e","en","em","er","es"]: add(st+e,"adj",a["lemma"],a["cefr"])
    return idx
FORMS=build_forms()
VE={v["id"]:v for v in m.LEX["verbs"]}; PE={p["id"]:p for p in m.LEX["prepositions"]}
def tok(s): return re.findall(r"[A-Za-zÄÖÜäöüß][A-Za-zÄÖÜäöüß-]*", s.replace("___"," "))
def primary_rc(s, facs, rcs):
    p=s["primary"]
    if p in m.RCS: return p
    pick={"art":"art","adj":"adj","noun":"noun","pron":"pron"}[p]
    for f,r in zip(facs,rcs):
        if f["word_class"]==pick: return r[0]
    return None
def run(verbose=True):
    # load seed batches
    seedlib.SEEDS.clear(); seedlib.DROPPED.clear()
    for f in sorted(glob.glob("src/seeds_*.py")):
        importlib.reload(importlib.import_module("src."+os.path.basename(f)[:-3])) if False else exec(compile(open(f,encoding="utf-8").read(),f,"exec"),{"__name__":"seedsrc"})
    out=[]; errs=[]; warns=[]
    topics=yaml.safe_load(open(os.path.join(m.D,"topics.yaml"),encoding="utf-8"))
    doms={d["id"]:d for d in topics["domains"]}
    banned=[re.compile(b,re.I) for b in topics["cliche_policy"]["banned_frames"]]
    blocked=topics["blocked_terms"]
    cliche=set(topics["cliche_policy"]["lemmas"])
    for i,s in enumerate(seedlib.SEEDS,1):
        if s.get("dropped"): continue   # filler-tail seed without another number cue: its id stays unused
        sid=f"seed.{i:04d}"; g=s["gap"]
        def E(msg): errs.append((sid,msg,s["sentence"]))
        def W(msg): warns.append((sid,msg,s["sentence"]))
        if s["sentence"].count("___")!=1: E("gap count"); continue
        if re.search(r"\s[.,!?;:]", s["sentence"]): E("space before punctuation (e.g. '___ ?')"); continue
        if s.get("cue") is None: E("number not forced by the sentence (no cue)"); continue
        try: variants,facs,chips=m.inflect(g)
        except Exception as e: E(f"inflect error {e}"); continue
        if list(variants)!=list(s["answers"]) and set(variants)!=set(s["answers"]): E(f"ANSWER MISMATCH typed={s['answers']} engine={variants}")
        elif variants[0]!=s["answers"][0]: W(f"variant order typed={s['answers']} engine={variants}")
        rcs=[m.resolve(f) for f in facs]
        if any(len(r)!=1 for r in rcs): E(f"facet resolve {rcs}"); continue
        rcl=[]; 
        for r in rcs:
            if r[0] not in rcl: rcl.append(r[0])
        pr=primary_rc(s,facs,rcs)
        if pr not in rcl: E(f"primary {s['primary']} not in {rcl}"); continue
        mx=max(lvi(m.RCS[r]["cefr"]) for r in rcl)
        if lvi(s["cefr"])<mx: E(f"seed cefr {s['cefr']} < rc cefr {LV[mx]} ({rcl})")
        if s["domain"] not in doms: E("domain")
        elif lvi(s["cefr"])<lvi(doms[s["domain"]]["cefr_min"]): W(f"domain {s['domain']} cefr_min {doms[s['domain']]['cefr_min']} > seed {s['cefr']}")
        # trigger
        tg=seedlib.trigger(s["trig"],g); tg["text_de"]=seedlib.a1_wording(tg["text_de"],s["cefr"])
        k,i2,_=s["trig"]
        if k=="verb":
            if i2 not in VE: E("verb id "+i2)
            elif g["case"] not in [x["case"] for x in VE[i2]["governs"]]: E(f"verb {i2} does not govern {g['case']}")
            elif lvi(VE[i2]["cefr"])>lvi(s["cefr"])+0: W(f"verb {i2} {VE[i2]['cefr']} > seed {s['cefr']}")
        if k=="prep":
            if i2 not in PE: E("prep id "+i2)
            elif g["case"] not in PE[i2]["governs"]: E(f"prep {i2} does not govern {g['case']}")
            elif lvi(PE[i2]["cefr"])>lvi(s["cefr"]): W(f"prep {i2} {PE[i2]['cefr']} > seed {s['cefr']}")
        # lemmas / level
        gl=[]
        if g["type"]=="np":
            gl=[g["noun"]]+list(g["adj"])
            n=m.NOUNS[g["noun"]]
            if lvi(n["cefr"])>lvi(s["cefr"])+1: E(f"gap noun {g['noun']} {n['cefr']} too hard for {s['cefr']}")
            for a in g["adj"]:
                if lvi(m.ADJS[a]["cefr"])>lvi(s["cefr"])+1: E(f"gap adj {a} too hard")
            if s["cefr"]=="A1" and (n["cefr"]!="A1"): E(f"A1 seed with non-A1 gap noun {g['noun']}")
            if s["cefr"]=="A1" and any(m.ADJS[a]["cefr"]!="A1" for a in g["adj"]): E("A1 seed with non-A1 adj")
        others=[]
        for w in tok(s["sentence"]):
            for (kk,l,c) in [x for x in FORMS.get(w,[]) if (x[0]=="noun")==w[0].isupper()]:
                if l not in gl and l not in others:
                    others.append(l)
                    if lvi(c)>lvi(s["cefr"]): W(f"outside-gap {kk} {l} {c} > seed {s['cefr']}")
        for l in s["lem"]:
            if l in VE and lvi(VE[l]["cefr"])>lvi(s["cefr"])+0 and l not in([i2] if k=="verb" else []): W(f"verb lem {l} {VE[l]['cefr']} > seed")
        # sentence checks
        full=s["sentence"].replace("___",variants[0])
        nw=len(s["sentence"].split())
        if s["cefr"]=="A1" and nw>15: W(f"A1 sentence {nw} words")
        if nw>24: W(f"long sentence {nw}")
        for b in banned:
            if b.search(full.lower()): E("banned frame "+b.pattern)
        for bt in blocked:
            if bt in full.lower(): E("blocked "+bt)
        if any(w in cliche for w in tok(s["sentence"])+[x for x in chips]): W("cliche lemma")
        # chips
        ch=chips
        if g["type"]=="pron": pass
        lem=[x for x in dict.fromkeys(list(s["lem"])+others)]
        rec=dict(id=sid,sentence=s["sentence"],gap=g,answers=list(variants),chips=ch,rc=rcl,primary=pr,
                 trigger=tg,cefr=s["cefr"],domain=s["domain"],register=s["register"],lemmas=lem,number_forced_by=s["cue"])
        if s["notes"]: rec["notes"]=s["notes"]
        out.append(rec)
    return out,errs,warns,doms
if __name__=="__main__":
    out,errs,warns,doms=run()
    print("seeds",len(out),"errors",len(errs),"warnings",len(warns))
    for e in errs[:80]: print("ERR",e)
    for w in warns[:60]: print("WARN",w)
    # coverage
    cov=Counter(); 
    for o in out:
        for r in o["rc"]: cov[r]+=1
    miss=[(r["code"],cov[r["code"]]) for r in m.TAX["rule_contexts"] if r.get("active",True) and cov[r["code"]]<2]
    print("RCs with <2 seeds:",len(miss)); print(miss)
    prim=Counter(o["primary"] for o in out)
    work=sum(1 for o in out if doms[o["domain"]]["work_related"])
    print("work share",round(work/len(out),3),"levels",Counter(o["cefr"] for o in out))
