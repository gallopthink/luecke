import _boot
import sys, re, glob; sys.path.insert(0,'.')
import nounlib, wikt
from nounlib import SEM, REG
from yamlout import sc, flow, record
from domains import DOMAIN_IDS
OVER = {"Herr": dict(akk_sg="Herrn", dat_sg="Herrn", gen_sg="Herrn"),
        "Nachbar": dict(akk_sg="Nachbarn", dat_sg="Nachbarn", gen_sg="Nachbarn"),
        "Name": dict(akk_sg="Namen", dat_sg="Namen", gen_sg="Namens")}
UNVERIFIED = {"Zielvereinbarung","Mitarbeitergespräch","Internetverbindung","Arbeitsweg","Deutschlandticket","Betriebsarzt","Bürgeramt","Videoanruf","Gleitzeit","Betriebsausflug","Solarenergie","Kundenberater","Kundenberaterin","Azubi","Laptop","Headset","Podcast","Plastik","Yoga","Burnout","E-Mail","App","Autopanne","Flugverspätung","Buchungsbestätigung","Städtetrip","Lieblingsserie","Handyspiel","Grillabend","Kneipentour","Kiezkneipe","Veedel","Karnevalsverein","Chatgruppe","Gruppenchat","Bildschirmzeit","Handyhülle","Datenvolumen","Lesebestätigung","Familienessen","Familienausflug","Putzplan","Reifenpanne","Nachtbus","Gästeliste","Geburtstagstorte","Geburtstagskind","Rosenmontagszug","Imbissbude","Pannenhilfe","Straßenlärm","Streamingdienst"}
def ndecl_forms(n):
    L=n["lemma"]
    if L in OVER: return OVER[L]["akk_sg"], OVER[L]["gen_sg"]
    s = L+"n" if L.endswith("e") else L+"en"
    return s, s
def load_adjs():
    out=[]; dom=[]; reg=[]
    for ln,line in enumerate(open('src/adjectives.txt',encoding='utf-8'),1):
        line=line.rstrip("\n")
        if not line.strip() or (line.startswith("#") and not line.startswith("##")): continue
        if line.startswith("##"):
            d=re.search(r"d=(\S+)",line); r=re.search(r"r=(\S+)",line)
            dom=d.group(1).split(",") if d else dom; reg=[REG[c] for c in r.group(1)] if r else reg; continue
        t=line.split(); e=dict(lemma=t[0],cefr=t[1],fit=t[2].split(","),domains=list(dom),register=list(reg),stem=None)
        for tok in t[3:]:
            if tok.startswith("d="): e["domains"]=tok[2:].split(",")
            elif tok.startswith("stem="): e["stem"]=tok[5:]
            elif tok.startswith("r="): e["register"]=[REG[c] for c in tok[2:]]
            else: raise SystemExit(f"adj line {ln}: {tok}")
        e["fit"]=["any"] if e["fit"]==["any"] else [SEM[s] for s in e["fit"]]
        out.append(e)
    return out
def load_vp():
    verbs=[];preps=[];mode=None
    for line in open('src/verbs_preps.txt',encoding='utf-8'):
        line=line.strip()
        if not line or line.startswith("# "): continue
        if line.startswith("##"): mode=line[2:].strip(); continue
        t=line.split("|")
        if mode=="verbs":
            gov=[dict(case=g.split(":")[0],role=g.split(":")[1]) for g in t[2].split(",")]
            lem=t[0].replace("_"," ")
            verbs.append(dict(id=t[0],lemma=lem,cefr=t[1],governs=gov))
        else:
            p=dict(id=t[0],lemma=t[0],cefr=t[1],governs=t[2].split(","))
            if len(t)>3: p["two_way"]=True
            preps.append(p)
    return verbs,preps
def main():
    nouns=nounlib.parse('src/nouns_*.txt')
    for n in nouns:
        if n["gen_sg"] is None:
            if n["n_decl"]:
                a,g=ndecl_forms(n); n["gen_sg"]=[g]
            else:
                n["gen_sg"]=nounlib.auto_gen(n["lemma"],n["gender"])
        if n["gen_sg"] is None: raise SystemExit("need gen: "+n["lemma"])
    import plural_affinity as _pa
    unknown=(_pa.HIGH|_pa.LOW)-{n["id"] for n in nouns}
    if unknown: raise SystemExit("plural_affinity: unknown noun ids "+", ".join(sorted(unknown)))
    adjs=load_adjs(); verbs,preps=load_vp()
    # dedupe adjectives (keep first)
    seen=set(); adjs2=[]
    for a in adjs:
        if a["lemma"] in seen: continue
        seen.add(a["lemma"]); adjs2.append(a)
    adjs=adjs2
    fw=[]; s=set()
    for w in open('src/function_words.txt',encoding='utf-8').read().split():
        if w.lower() in s: continue
        s.add(w.lower()); fw.append(w)
    nl={n["lemma"].lower() for n in nouns}
    fw=[w for w in fw if w.lower() not in nl]
    L=["# Lexikon: Nomen, Adjektive, Verben (Rektion), Praepositionen, Funktionswoerter.","# Genus/Plural/Genitiv gegen Wiktionary (german-nouns-Dump) und eigene Duden-Kenntnis geprueft; siehe docs/04-grammar-notes.md.","version: 1","","nouns:"]
    for n in nouns:
        rec=dict(lemma=n["lemma"])
        if n["id"]!=n["lemma"]: rec["id"]=n["id"]
        rec["gender"]=n["gender"]
        rec["plural"]=n["plural"]
        rec["plural_class"]=n["plural_class"]
        rec["gen_sg"]=n["gen_sg"]
        rec["n_decl"]=n["n_decl"]
        rec["cefr"]=n["cefr"]
        rec["domains"]=n["domains"]
        rec["register"]=n["register"]
        rec["sem"]=n["sem"]
        rec["plural_affinity"]=n["plural_affinity"]
        if n["singular_only"]: rec["singular_only"]=True
        if n["lemma"] in UNVERIFIED: rec["verified"]=False
        if n["lemma"] in OVER:
            o=OVER[n["lemma"]]; rec["overrides"]={k:v for k,v in o.items() if k in("akk_sg","dat_sg","gen_sg")}
        L.append(record(rec))
    L+=["","adjectives:"]
    for a in adjs:
        rec=dict(lemma=a["lemma"],cefr=a["cefr"],domains=a["domains"],register=a["register"],sem_fit=a["fit"],stem=a["stem"])
        L.append(record(rec))
    L+=["","verbs:"]
    for v in verbs: L.append(record(dict(id=v["id"],lemma=v["lemma"],cefr=v["cefr"],governs=v["governs"])))
    L+=["","prepositions:"]
    for p in preps:
        rec=dict(id=p["id"],lemma=p["lemma"],cefr=p["cefr"],governs=p["governs"])
        if p.get("two_way"): rec["two_way"]=True
        if p["id"]=="wegen": rec["note"]="umgangssprachlich auch Dativ; der Generator darf nur Genitiv verlangen"
        if p["id"] in ("trotz","während","statt"): rec["note"]="umgangssprachlich auch Dativ; der Generator darf nur Genitiv verlangen"
        if p["id"]=="bis": rec["note"]="meist ohne Artikel (bis Montag); bei Orten mit zu + Dativ (bis zum Bahnhof)"
        if p["id"]=="entlang": rec["note"]="steht nach dem Nomen mit Akkusativ (den Fluss entlang); vor dem Nomen mit Genitiv (entlang des Flusses)"
        if p["id"] in("binnen","entgegen","gemäß"): rec["note"]="nur in formellen Texten; nur selten als Trigger verwenden"
        L.append(record(rec))
    L+=["","function_words:","  "+flow(fw)]
    open('../../data/grammar/lexicon.yaml','w',encoding='utf-8').write("\n".join(L)+"\n")
    print(len(nouns),len(adjs),len(verbs),len(preps),len(fw))
if __name__=="__main__": main()
