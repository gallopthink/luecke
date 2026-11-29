import _boot
import sys; sys.path.insert(0,'.')
import nounlib, wikt
from collections import Counter
nouns = nounlib.parse('src/nouns_*.txt')
seen=Counter(n["lemma"] for n in nouns)
print("dups:", [k for k,v in seen.items() if v>1])
issues=[]
for n in nouns:
    L=n["lemma"]; g=n["gender"]
    # gen
    if n["gen_sg"] is None:
        if n["n_decl"]:
            pass
        else:
            ag = nounlib.auto_gen(L,g)
            if ag is None: issues.append((L,"NEED gen"))
            else: n["gen_sg"]=ag
    rows = wikt.lookup(L)
    rows = [r for r in rows if r["genus"]]
    if not rows:
        issues.append((L,"not in wiktionary")); continue
    gs=set().union(*[r["genus"] for r in rows])
    if g not in gs: issues.append((L,f"gender {g} not in {gs}"))
    elif len(gs)>1: issues.append((L,f"AMBIG gender {gs} chose {g}"))
    # match rows with chosen gender
    rr=[r for r in rows if g in r["genus"]]
    pls=set().union(*[r["pl"] for r in rr]); gens=set().union(*[r["gen"] for r in rr])
    if n["plural"] is not None:
        if pls and n["plural"] not in pls: issues.append((L,f"plural {n['plural']} not in {pls}"))
        if not pls: issues.append((L,f"wikt has no plural; mine {n['plural']}"))
    else:
        if pls: issues.append((L,f"singular_only but wikt pl {pls}"))
    if not n["n_decl"] and n["gen_sg"]:
        mine=set(n["gen_sg"])
        if gens and not mine<=gens: issues.append((L,f"gen {mine} not subset of {gens}"))
        if gens and (gens-mine) and len(gens-mine)>0: issues.append((L,f"info: wikt extra gen {gens-mine} (mine {mine})"))
    if n["plural_class"]=="irregular": issues.append((L,f"info irregular {n['plural']}"))
for i in issues: print(i)
print(Counter(n["plural_class"] for n in nouns))
