import _boot
import sys; sys.path.insert(0,'.')
import miniinfl as m
from collections import Counter
errs=[]
CASES=["nom","akk","dat","gen"]; GNS=["m","f","n","pl"]
facets=[]
for dt in ["def","indef","neg","poss","dem"]:
    for c in CASES:
        for g in GNS:
            if dt=="indef" and g=="pl": continue
            facets.append(dict(word_class="art",det_type=dt,case=c,gn=g))
for d in ["weak","strong","mixed"]:
    for c in CASES:
        for g in GNS: facets.append(dict(word_class="adj",decl=d,case=c,gn=g))
P=list(m.PAR["pronouns"]["personal"])
for p in P:
    for c in CASES: facets.append(dict(word_class="pron",pron_type="personal",case=c,person=p))
    for c in ["akk","dat"]: facets.append(dict(word_class="pron",pron_type="reflexive",case=c,person=p))
for pt in ["relative","possessive","demonstrative"]:
    for c in CASES:
        for g in GNS: facets.append(dict(word_class="pron",pron_type=pt,case=c,gn=g))
for c in CASES: facets.append(dict(word_class="pron",pron_type="interrogative",case=c))
for ph,cs,gns in [("indef_man",["akk","dat"],[None]),("indef_jemand",["akk","dat"],[None]),("indef_einer",["nom","akk","dat"],GNS)]:
    for c in cs:
        for g in gns:
            f=dict(word_class="pron",pron_type="indefinite",phenomenon=ph,case=c)
            if g: f["gn"]=g
            facets.append(f)
for pc in m.PAR["nouns"]["plural_classes"]: facets.append(dict(word_class="noun",phenomenon="plural_formation",plural_class=pc))
facets.append(dict(word_class="noun",phenomenon="dat_pl_n")); facets.append(dict(word_class="noun",phenomenon="gen_sg_s"))
for c in ["akk","dat","gen"]: facets.append(dict(word_class="noun",phenomenon="n_declension",case=c))
unc=[];amb=[]
for f in facets:
    r=m.resolve(f)
    if len(r)==0: unc.append(f)
    elif len(r)>1: amb.append((f,r))
print("facets",len(facets),"uncovered",len(unc),"ambiguous",len(amb))
for f in unc: print(" UNCOVERED",f)
for f in amb: print(" AMBIG",f)
# structural checks
import yaml
tax=m.TAX; codes={r["code"] for r in tax["rule_contexts"]}; rules={r["id"] for r in tax["rules"]}; topics={t["id"] for t in tax["topics"]}
LV="A1 A2 B1 B2 C1 C2".split()
for r in tax["rules"]:
    if r["topic"] not in topics: errs.append(("rule topic",r["id"]))
for r in tax["rule_contexts"]:
    if r["rule"] not in rules: errs.append(("rc rule",r["code"]))
    if LV.index(r["cefr"])<LV.index(next(x["cefr"] for x in tax["rules"] if x["id"]==r["rule"])): errs.append(("rc<rule cefr",r["code"]))
    for k in ["prerequisites","confusions"]:
        for x in r[k]:
            if x not in codes: errs.append((k,r["code"],x))
    if r["parent"] not in rules and r["parent"] not in codes: errs.append(("parent",r["code"]))
    for p in r["prerequisites"]:
        if LV.index(m.RCS[p]["cefr"])>LV.index(r["cefr"]): errs.append(("prereq cefr",r["code"],p))
    if not 0.5<=r["difficulty_weight"]<=3.0: errs.append(("weight",r["code"]))
# acyclic
import graphlib
ts=graphlib.TopologicalSorter({r["code"]:r["prerequisites"] for r in tax["rule_contexts"]})
try: ts.prepare()
except graphlib.CycleError as e: errs.append(("cycle",str(e)))
print("structural errors:",errs)
print("by rule:",Counter(r["rule"] for r in tax["rule_contexts"]))
