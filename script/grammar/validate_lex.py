import _boot
import sys; sys.path.insert(0,'.')
import miniinfl as m, wikt, yaml
from collections import Counter
from nounlib import umlaut, classify
from domains import DOMAIN_IDS
errs=[]; warns=[]
sem=[l.strip() for l in open('../../data/grammar/sem_classes.txt',encoding='utf-8') if l.strip() and not l.startswith('#')]
lex=m.LEX
ids=Counter((n.get("id") or n["lemma"]) for n in lex["nouns"])
for k,v in ids.items():
    if v>1: errs.append(("dup noun id",k))
for n in lex["nouns"]:
    L=n["lemma"]
    if n["gender"] not in("m","f","n"): errs.append(("gender",L))
    for d in n["domains"]:
        if d not in DOMAIN_IDS: errs.append(("domain",L,d))
    for s in n["sem"]:
        if s not in sem: errs.append(("sem",L,s))
    if n.get("singular_only"):
        if n["plural"] is not None or n["plural_class"] is not None: errs.append(("so plural",L))
    else:
        pc=classify(L,n["plural"])
        if pc!=n["plural_class"]: errs.append(("class",L,pc,n["plural_class"]))
        if n["plural_class"].startswith("umlaut") and umlaut(L)==L: errs.append(("umlaut no change",L))
        if n["plural_class"].startswith("umlaut") and n["plural"][:len(L)-3]==L[:len(L)-3] and umlaut(L)==L: pass
    g=n["gen_sg"]
    if not g: errs.append(("gen empty",L))
    if n["gender"]=="f" and g!=[L]: errs.append(("f gen",L))
    if n["gender"] in "mn" and not n["n_decl"] and not all(x.endswith(("s","es")) for x in g): errs.append(("gen ending",L,g))
    if n["n_decl"] and n["gender"]!="m": errs.append(("ndecl gender",L))
    if n["gender"]=="f" and n["n_decl"]: errs.append(("f ndecl",L))
    # n_decl check vs wikt
    if n["n_decl"]:
        rows=[r for r in wikt.lookup(L) if "m" in r["genus"]]
        obl=m.noun_forms(n,"dat","sg")[0][0]; gen=m.noun_forms(n,"gen","sg")[0][0]
        w=set().union(*[r["dat"] for r in rows]) if rows else set(); wg=set().union(*[r["gen"] for r in rows]) if rows else set()
        if rows and (obl not in w or gen not in wg): warns.append(("ndecl vs wikt",L,obl,w,gen,wg))
        if n["plural"] not in (obl,): warns.append(("ndecl plural != obl",L,n["plural"],obl))
    if n["cefr"] not in("A1","A2","B1","B2","C1","C2"): errs.append(("cefr",L))
adjs=Counter(a["lemma"] for a in lex["adjectives"])
for k,v in adjs.items():
    if v>1: errs.append(("dup adj",k))
for a in lex["adjectives"]:
    L=a["lemma"]
    try: m.adj_stem(L)
    except Exception as e: errs.append(("adj stem",L))
    for d in a["domains"]:
        if d not in DOMAIN_IDS: errs.append(("adj domain",L,d))
    for s in a["sem_fit"]:
        if s!="any" and s not in sem: errs.append(("adj sem",L,s))
    if L.endswith("el") and not a.get("stem") and L not in("hell",): warns.append(("adj -el no stem",L))
    if L.endswith("er") and not a.get("stem") and L in("teuer",): errs.append(("teuer",))
vids={v["id"] for v in lex["verbs"]}; pids={p["id"] for p in lex["prepositions"]}
for r in m.TAX["rule_contexts"]:
    for t in r["triggers"]:
        if t=="any": continue
        k,_,i=t.partition(":")
        if k=="verb" and i not in vids: errs.append(("trigger verb",r["code"],i))
        if k=="prep" and i not in pids: errs.append(("trigger prep",r["code"],i))
fw={w.lower() for w in lex["function_words"]}
nl={n["lemma"].lower() for n in lex["nouns"]}
if fw&nl: errs.append(("fw/noun overlap",fw&nl))
print("nouns",len(lex["nouns"]),"adj",len(lex["adjectives"]),"verbs",len(lex["verbs"]),"preps",len(lex["prepositions"]),"fw",len(lex["function_words"]))
print("errors",errs); 
for w in warns: print("warn",w)
print(Counter(n["domains"][0] for n in lex["nouns"]).most_common())
