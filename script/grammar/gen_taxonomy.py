import _boot
"""Generates data/grammar/taxonomy.yaml from compact definitions. Run: python3 gen_taxonomy.py"""
import sys, yaml; sys.path.insert(0,'.')
from yamlout import sc, flow, record
PAR = yaml.safe_load(open('../../data/grammar/paradigms.yaml',encoding='utf-8'))
CASES=["nom","akk","dat","gen"]; GNS=["m","f","n","pl"]
CASE_DE=dict(nom="Nominativ",akk="Akkusativ",dat="Dativ",gen="Genitiv")
GN_DE=dict(m="maskulin",f="feminin",n="neutral",pl="Plural")
LV=["A1","A2","B1","B2","C1"]
def lvmax(a,b): return a if LV.index(a)>=LV.index(b) else b
BASEW={"A1":1.0,"A2":1.3,"B1":1.7,"B2":2.1,"C1":2.6}
TRIG={"nom":["construction:subjekt","verb:sein","verb:werden","verb:bleiben"],
      "akk":["verb:haben","verb:brauchen","verb:suchen","prep:für","prep:ohne","prep:durch"],
      "dat":["verb:helfen","verb:geben","verb:danken","prep:mit","prep:bei","prep:nach"],
      "gen":["prep:wegen","prep:trotz","prep:während","prep:statt","verb:gedenken"]}
CASE_CONF={"nom":["akk","dat"],"akk":["dat","nom"],"dat":["akk","gen"],"gen":["dat","akk"]}
GN_PARTNER={"m":"n","n":"m","f":"pl","pl":"f"}
topics=[("nominativ","Nominativ",10),("akkusativ","Akkusativ",20),("dativ","Dativ",30),("genitiv","Genitiv",40),
        ("adjektivendungen","Adjektivendungen",50),("pronomen","Pronomen",60),("nomen","Nomen: Endungen und Plural",70),("verben","Verben: werden",80),("satzbau","Satzbau: Wortstellung",90),("praepositionen","Präpositionen: Welche passt?",100)]
rules=[]; rcs=[]
def rule(id_,topic,title,pos): rules.append(dict(id=id_,topic=topic,title_de=title,cefr=None,position=pos,rulecard=id_))
def rc(code,rule_id,cefr,title,attrs,prereq=None,conf=None,trig=None,wadj=0.0):
    rcs.append(dict(code=code,rule=rule_id,cefr=cefr,title_de=title,difficulty_weight=None,parent=rule_id,
        prerequisites=prereq or [],attrs=attrs,triggers=trig or ["any"],confusions=conf or [],_w=wadj))
# ---------- ARTICLES
DETS={"DEF":("def","bestimmter Artikel"),"EIN":(["indef","neg","poss"],"ein-Wort (ein, kein, mein ...)"),"DEM":("dem","dieser-Wort (dieser, jeder, welcher ...)")}
def form(t,c,g):
    if t=="DEF": return PAR["articles"]["def"]["forms"][c][g]
    if t=="EIN":
        v=PAR["articles"]["neg"]["forms"][c][g]; i=PAR["articles"]["indef"]["forms"][c][g]
        return f"{i}/{v}" if i and i!=v else v
    e=PAR["demonstratives"]["endings"][c][g]; return "dies"+e
LVL_ART={"DEF":{"nom":dict(m="A1",f="A1",n="A1",pl="A1"),"akk":dict(m="A1",f="A1",n="A1",pl="A1"),"dat":dict(m="A1",f="A1",n="A1",pl="A2"),"gen":dict(m="B1",f="B1",n="B1",pl="B1")},
         "EIN":{"nom":dict(m="A1",f="A1",n="A1",pl="A2"),"akk":dict(m="A1",f="A1",n="A1",pl="A2"),"dat":dict(m="A2",f="A2",n="A2",pl="A2"),"gen":dict(m="B1",f="B1",n="B1",pl="B1")},
         "DEM":{"nom":dict(m="A2",f="A2",n="A2",pl="A2"),"akk":dict(m="A2",f="A2",n="A2",pl="A2"),"dat":dict(m="B1",f="B1",n="B1",pl="B1"),"gen":dict(m="B2",f="B2",n="B2",pl="B2")}}
for c in CASES:
    rule(f"ART.{c.upper()}",c.replace("nom","nominativ").replace("akk","akkusativ").replace("dat","dativ").replace("gen","genitiv"),
         f"Artikel im {CASE_DE[c]}",{"nom":110,"akk":120,"dat":130,"gen":140}[c])
for t in ["DEF","EIN","DEM"]:
    for c in CASES:
        for g in GNS:
            code=f"ART.{c.upper()}.{g.upper()}.{t}"
            if t=="DEF": pre=[] if c=="nom" else [f"ART.NOM.{g.upper()}.DEF"]
            else: pre=[f"ART.{c.upper()}.{g.upper()}.DEF"]
            others=[f"ART.{o.upper()}.{g.upper()}.{t}" for o in CASE_CONF[c]]+[f"ART.{c.upper()}.{GN_PARTNER[g].upper()}.{t}"]
            title=f"{CASE_DE[c]}, {GN_DE[g]}, {DETS[t][1]} ({form(t,c,g)})"
            rc(code,f"ART.{c.upper()}",LVL_ART[t][c][g],title,dict(word_class="art",det_type=DETS[t][0],case=c,gn=g),pre,others,TRIG[c],
               wadj={"nom":0,"akk":0.05,"dat":0.15,"gen":0.25}[c]+(0.05 if t!="DEF" else 0)+(0.05 if g=="pl" else 0))
# ---------- ADJECTIVES
rule("ADJ.WEAK","adjektivendungen","Adjektivendungen nach der/dieser und nach ein/kein/mein (meist -e/-en)",310)
rule("ADJ.MIXED","adjektivendungen","Adjektivendungen nach ein/kein/mein: -er, -es",320)
rule("ADJ.STRONG","adjektivendungen","Adjektivendungen ohne Artikel (starke Deklination)",330)
SPECIAL_MIXED={("nom","m"),("nom","n"),("akk","n")}
LVL_ADJ={"weak":{"nom":"A2","akk":"A2","dat":"B1","gen":"B2"},"strong":{"nom":"B1","akk":"B1","dat":"B1","gen":"C1"}}
ADJ_DE={"weak":"nach der/dieser/ein/kein/mein","strong":"ohne Artikel","mixed":"nach ein/kein/mein"}
for d in ["weak","mixed","strong"]:
    for c in CASES:
        for g in GNS:
            if d=="mixed" and (c,g) not in SPECIAL_MIXED: continue
            end=PAR["adjective"]["declensions"][d][c][g]
            code=f"ADJ.{c.upper()}.{g.upper()}.{d.upper()}"
            if d=="weak": decl=["weak"] if (c,g) in SPECIAL_MIXED else ["weak","mixed"]
            else: decl=d
            if d=="weak": pre=[f"ART.{c.upper()}.{g.upper()}.DEF"]
            elif d=="mixed": pre=[f"ART.{c.upper()}.{g.upper()}.EIN",f"ADJ.{c.upper()}.{g.upper()}.WEAK"]
            else: pre=[f"ADJ.{c.upper()}.{g.upper()}.WEAK"]
            lv="A2" if d=="mixed" else LVL_ADJ[d][c]
            if d=="weak" and (c,g)==("nom","pl"): lv="A2"
            conf=[]
            for oc in CASE_CONF[c]:
                if d=="mixed": conf.append(f"ADJ.{oc.upper()}.{g.upper()}.{'MIXED' if (oc,g) in SPECIAL_MIXED else 'WEAK'}")
                else: conf.append(f"ADJ.{oc.upper()}.{g.upper()}.{d.upper()}")
            if d=="strong": conf.append(f"ADJ.{c.upper()}.{g.upper()}.WEAK")
            if d=="mixed": conf.append(f"ADJ.{c.upper()}.{g.upper()}.WEAK")
            conf=[x for x in conf if x!=code]
            scope={"weak":"nach der/dieser und (außer Nom. m/n, Akk. n) nach ein/kein/mein","mixed":"nach ein/kein/mein","strong":"ohne Artikel"}[d]
            title=f"Adjektiv, {CASE_DE[c]}, {GN_DE[g]}, {scope} (-{end})"
            rc(code,f"ADJ.{d.upper()}",lv,title,dict(word_class="adj",decl=decl,case=c,gn=g),pre,conf,TRIG[c],
               wadj={"nom":0,"akk":0.05,"dat":0.15,"gen":0.25}[c]+(0.15 if d=="strong" else 0)+(0.1 if d=="mixed" else 0))
# ---------- PRONOUNS: personal
PER=["1sg","2sg","3sg_m","3sg_f","3sg_n","1pl","2pl","3pl","formal"]
PER_DE=dict(**{"1sg":"ich","2sg":"du","3sg_m":"er","3sg_f":"sie (Singular)","3sg_n":"es","1pl":"wir","2pl":"ihr","3pl":"sie (Plural)","formal":"Sie (höflich)"})
for c,t,pos in [("nom","PRON.PERS.NOM",410),("akk","PRON.PERS.AKK",420),("dat","PRON.PERS.DAT",430),("gen","PRON.PERS.GEN",440)]:
    rule(t,{"nom":"nominativ","akk":"akkusativ","dat":"dativ","gen":"genitiv"}[c],f"Personalpronomen im {CASE_DE[c]}",pos)
rc("PRON.PERS.NOM.SG","PRON.PERS.NOM","A1","Personalpronomen, Nominativ: ich, du, er, sie, es",dict(word_class="pron",pron_type="personal",case="nom",person=["1sg","2sg","3sg_m","3sg_f","3sg_n"]),[],["PRON.PERS.AKK.1SG","PRON.PERS.NOM.PL"],TRIG["nom"])
rc("PRON.PERS.NOM.PL","PRON.PERS.NOM","A1","Personalpronomen, Nominativ: wir, ihr, sie, Sie",dict(word_class="pron",pron_type="personal",case="nom",person=["1pl","2pl","3pl","formal"]),[],["PRON.PERS.NOM.SG","PRON.PERS.AKK.1PL"],TRIG["nom"])
LV_AKK=dict(zip(PER,["A1","A1","A1","A1","A1","A1","A2","A2","A2"]))
LV_DAT=dict(zip(PER,["A1","A1","A2","A2","A2","A2","A2","A2","A2"]))
for p in PER:
    P=p.upper(); nomrc="PRON.PERS.NOM.SG" if p in ("1sg","2sg","3sg_m","3sg_f","3sg_n") else "PRON.PERS.NOM.PL"
    pa=PAR["pronouns"]["personal"][p]
    rc(f"PRON.PERS.AKK.{P}","PRON.PERS.AKK",LV_AKK[p],f"Personalpronomen, Akkusativ, {PER_DE[p]} ({pa['akk']})",dict(word_class="pron",pron_type="personal",case="akk",person=p),[nomrc],[f"PRON.PERS.DAT.{P}",nomrc],TRIG["akk"],0.05)
    rc(f"PRON.PERS.DAT.{P}","PRON.PERS.DAT",LV_DAT[p],f"Personalpronomen, Dativ, {PER_DE[p]} ({pa['dat']})",dict(word_class="pron",pron_type="personal",case="dat",person=p),[f"PRON.PERS.AKK.{P}"],[f"PRON.PERS.AKK.{P}",nomrc],TRIG["dat"],0.15)
rc("PRON.PERS.GEN.ALL","PRON.PERS.GEN","C1","Personalpronomen, Genitiv: meiner, deiner, seiner, ihrer, unser, euer, Ihrer",dict(word_class="pron",pron_type="personal",case="gen"),["PRON.PERS.DAT.3SG_M"],["PRON.PERS.DAT.3SG_M","PRON.PERS.AKK.3SG_M"],TRIG["gen"],0.3)
# reflexive
rule("PRON.REFL.AKK","pronomen","Reflexivpronomen im Akkusativ (mich, dich, sich ...)",510)
rule("PRON.REFL.DAT","pronomen","Reflexivpronomen im Dativ (mir, dir, sich ...)",520)
REFL=[("1SG",["1sg"],"ich","1SG"),("2SG",["2sg"],"du","2SG"),("3",["3sg_m","3sg_f","3sg_n","3pl","formal"],"er/sie/es/sie/Sie","3SG_M"),("1PL",["1pl"],"wir","1PL"),("2PL",["2pl"],"ihr","2PL")]
for code,pl,lab,pp in REFL:
    fa=PAR["pronouns"]["reflexive"][pl[0]]
    rc(f"PRON.REFL.AKK.{code}","PRON.REFL.AKK","A2",f"Reflexivpronomen, Akkusativ, {lab} ({fa['akk']})",dict(word_class="pron",pron_type="reflexive",case="akk",person=pl if len(pl)>1 else pl[0]),[f"PRON.PERS.AKK.{pp}"],[f"PRON.REFL.DAT.{code}",f"PRON.PERS.AKK.{pp}"],["verb:sich_freuen","verb:sich_beeilen","verb:sich_treffen","verb:sich_entscheiden"],0.05)
    rc(f"PRON.REFL.DAT.{code}","PRON.REFL.DAT","B1",f"Reflexivpronomen, Dativ, {lab} ({fa['dat']})",dict(word_class="pron",pron_type="reflexive",case="dat",person=pl if len(pl)>1 else pl[0]),[f"PRON.REFL.AKK.{code}",f"PRON.PERS.DAT.{pp}"],[f"PRON.REFL.AKK.{code}",f"PRON.PERS.DAT.{pp}"],["verb:sich_merken","verb:sich_kaufen","verb:sich_überlegen","verb:sich_ansehen"],0.2)
# relative
rule("PRON.REL","pronomen","Relativpronomen (der, die, das, dessen, deren ...)",530)
LV_REL={"nom":dict(m="B1",f="B1",n="B1",pl="B1"),"akk":dict(m="B1",f="B1",n="B1",pl="B1"),"dat":dict(m="B1",f="B1",n="B1",pl="B2"),"gen":dict(m="B2",f="B2",n="B2",pl="B2")}
for c in CASES:
    for g in GNS:
        pre=[f"ART.{c.upper()}.{g.upper()}.DEF"] + ([] if c=="nom" else [f"PRON.REL.NOM.{g.upper()}"])
        conf=[f"PRON.REL.{o.upper()}.{g.upper()}" for o in CASE_CONF[c]]+[f"PRON.REL.{c.upper()}.{GN_PARTNER[g].upper()}"]
        rc(f"PRON.REL.{c.upper()}.{g.upper()}","PRON.REL",LV_REL[c][g],f"Relativpronomen, {CASE_DE[c]}, {GN_DE[g]} ({PAR['pronouns']['relative'][g][c]})",dict(word_class="pron",pron_type="relative",case=c,gn=g),pre,conf,["construction:relativsatz"],{"nom":0.1,"akk":0.15,"dat":0.3,"gen":0.45}[c])
# possessive pronouns (stand-alone)
rule("PRON.POSS","pronomen","Possessivpronomen ohne Nomen (meiner, meine, meins ...)",540)
LV_POSS=dict(nom="B1",akk="B1",dat="B2")
for c in ["nom","akk","dat"]:
    cs=["dat","gen"] if c=="dat" else c
    ttl={"nom":"Nominativ","akk":"Akkusativ","dat":"Dativ (Genitiv ist ungebräuchlich und wird nicht geübt)"}[c]
    rc(f"PRON.POSS.{c.upper()}","PRON.POSS",LV_POSS[c],f"Possessivpronomen allein stehend, {ttl} (z. B. {PAR['pronouns']['possessive']['mein'][c]['m']})",dict(word_class="pron",pron_type="possessive",case=cs),[f"ART.{c.upper()}.M.EIN"],[f"PRON.POSS.{o.upper()}" for o in CASE_CONF[c] if o!="gen"],["construction:possessivpronomen"],{"nom":0.1,"akk":0.15,"dat":0.3}[c])
rule("PRON.DEM","pronomen","Demonstrativpronomen allein stehend (der, die, das, denen, dessen ...)",550)
LV_DEM=dict(nom="B1",akk="B1",dat="B2",gen="C1")
for c in CASES:
    rc(f"PRON.DEM.{c.upper()}","PRON.DEM",LV_DEM[c],f"Demonstrativpronomen allein stehend, {CASE_DE[c]} (z. B. {PAR['pronouns']['demonstrative']['m'][c] if isinstance(PAR['pronouns']['demonstrative']['m'][c],str) else PAR['pronouns']['demonstrative']['m'][c][0]})",dict(word_class="pron",pron_type="demonstrative",case=c),[f"ART.{c.upper()}.M.DEF"],[f"PRON.DEM.{o.upper()}" for o in CASE_CONF[c]],["construction:demonstrativ"],{"nom":0.1,"akk":0.15,"dat":0.3,"gen":0.5}[c])
# interrogative pronoun "wer" (questions about a person)
rule("PRON.INT","pronomen","Fragewort nach Personen (wer, wen, wem, wessen)",560)
INT_F=PAR["pronouns"]["interrogative"]["wer"]
LV_INT=dict(nom="A1",akk="A1",dat="A2",gen="C1")  # wessen: written, formal German (owner 2026-11-30); spoken: "Wem gehört ...?"
INT_PRE=dict(nom=[],akk=["PRON.INT.NOM"],dat=["PRON.INT.AKK"],gen=["PRON.INT.DAT"])
for c in CASES:
    rc(f"PRON.INT.{c.upper()}","PRON.INT",LV_INT[c],f"Fragewort nach Personen, {CASE_DE[c]} ({INT_F[c]})",dict(word_class="pron",pron_type="interrogative",case=c),INT_PRE[c],[f"PRON.INT.{o.upper()}" for o in CASE_CONF[c]],["construction:fragewort"],{"nom":0.0,"akk":0.1,"dat":0.2,"gen":0.35}[c])
# indefinite pronouns: man (einen, einem), jemand / niemand, einer / keiner standing alone
rule("PRON.INDEF","pronomen","Indefinitpronomen (man, jemand, niemand, einer, keiner)",570)
INDEF=[("MAN.AKK","indef_man","akk","B1","man im Akkusativ: einen (Das macht einen müde)",["PRON.PERS.AKK.3SG_M"],["PRON.INDEF.MAN.DAT"],0.15),
       ("MAN.DAT","indef_man","dat","B1","man im Dativ: einem (Das kann einem passieren)",["PRON.INDEF.MAN.AKK"],["PRON.INDEF.MAN.AKK"],0.2),
       ("JEMAND.AKK","indef_jemand","akk","A2","jemand, niemand im Akkusativ: jemanden, niemanden",[],["PRON.INDEF.JEMAND.DAT"],0.05),
       ("JEMAND.DAT","indef_jemand","dat","B1","jemand, niemand im Dativ: jemandem, niemandem",["PRON.INDEF.JEMAND.AKK"],["PRON.INDEF.JEMAND.AKK"],0.15),
       ("EINER.NOM","indef_einer","nom","A2","einer, keiner allein stehend, Nominativ (einer, eine, eins, welche)",["ART.NOM.M.EIN"],["PRON.INDEF.EINER.AKK"],0.1),
       ("EINER.AKK","indef_einer","akk","A2","einer, keiner allein stehend, Akkusativ (einen, eine, eins, welche)",["ART.AKK.M.EIN"],["PRON.INDEF.EINER.NOM","PRON.INDEF.EINER.DAT"],0.1),
       ("EINER.DAT","indef_einer","dat","B1","einer, keiner allein stehend, Dativ (einem, einer, einem)",["PRON.INDEF.EINER.AKK"],["PRON.INDEF.EINER.AKK"],0.2)]
for code,ph,c,lv,title,pre,conf,w in INDEF:
    rc(f"PRON.INDEF.{code}","PRON.INDEF",lv,title,dict(word_class="pron",pron_type="indefinite",phenomenon=ph,case=c),pre,conf,["construction:indefinitpronomen"],w)
# ---------- NOUNS
rule("NOUN.PL","nomen","Pluralformen der Nomen",610)
rule("NOUN.DATPL","nomen","Nomen im Dativ Plural (-n)",620)
rule("NOUN.GEN","nomen","Nomen im Genitiv Singular (-s / -es)",630)
rule("NOUN.NDECL","nomen","n-Deklination (der Kunde, des Kunden)",640)
PLC=[("E","e","A1","Plural auf -e (Tag, Tage)",["NOUN.PL.UMLAUT_E","NOUN.PL.EN"]),
     ("UMLAUT_E","umlaut_e","A1","Plural mit Umlaut und -e (Stadt, Städte)",["NOUN.PL.E","NOUN.PL.UMLAUT_ER"]),
     ("ER","er","A1","Plural auf -er (Kind, Kinder)",["NOUN.PL.UMLAUT_ER","NOUN.PL.E"]),
     ("UMLAUT_ER","umlaut_er","A1","Plural mit Umlaut und -er (Haus, Häuser)",["NOUN.PL.ER","NOUN.PL.UMLAUT_E"]),
     ("N","n","A1","Plural auf -n (Lampe, Lampen)",["NOUN.PL.EN","NOUN.PL.NEN"]),
     ("EN","en","A1","Plural auf -en (Frau, Frauen)",["NOUN.PL.N","NOUN.PL.E"]),
     ("NEN","nen","A1","Plural auf -nen bei Wörtern auf -in (Kollegin, Kolleginnen)",["NOUN.PL.EN","NOUN.PL.N"]),
     ("S","s","A1","Plural auf -s (Auto, Autos)",["NOUN.PL.ZERO","NOUN.PL.E"]),
     ("ZERO","zero","A1","Plural ohne Endung (Lehrer, Lehrer)",["NOUN.PL.UMLAUT","NOUN.PL.N"]),
     ("UMLAUT","umlaut","A1","Plural nur mit Umlaut (Mutter, Mütter)",["NOUN.PL.ZERO","NOUN.PL.UMLAUT_E"]),
     ("IRREGULAR","irregular","A2","Besondere Pluralformen (Thema, Themen; Museum, Museen)",["NOUN.PL.EN","NOUN.PL.S"])]
for code,pc,lv,title,conf in PLC:
    rc(f"NOUN.PL.{code}","NOUN.PL",lv,title,dict(word_class="noun",phenomenon="plural_formation",plural_class=pc),[],conf,["any"],0.1 if code in("UMLAUT_E","UMLAUT","UMLAUT_ER","IRREGULAR") else 0)
rc("NOUN.DATPL.N","NOUN.DATPL","A2","Dativ Plural: Nomen bekommt -n (mit den Kindern)",dict(word_class="noun",phenomenon="dat_pl_n"),["ART.DAT.PL.DEF"],["ART.DAT.PL.DEF"],TRIG["dat"],0.15)
rc("NOUN.GEN.SG.S","NOUN.GEN","B1","Genitiv Singular: maskulin und neutral auf -s oder -es (des Tages, des Büros)",dict(word_class="noun",phenomenon="gen_sg_s"),["ART.GEN.M.DEF"],["ART.GEN.M.DEF"],TRIG["gen"],0.2)
rc("NOUN.NDECL.AKK","NOUN.NDECL","B1","n-Deklination, Akkusativ (den Kunden)",dict(word_class="noun",phenomenon="n_declension",case="akk"),["ART.AKK.M.DEF"],["NOUN.NDECL.DAT","ART.AKK.M.DEF"],TRIG["akk"],0.2)
rc("NOUN.NDECL.DAT","NOUN.NDECL","B1","n-Deklination, Dativ (dem Kunden)",dict(word_class="noun",phenomenon="n_declension",case="dat"),["ART.DAT.M.DEF","NOUN.NDECL.AKK"],["NOUN.NDECL.AKK","ART.DAT.M.DEF"],TRIG["dat"],0.25)
rc("NOUN.NDECL.GEN","NOUN.NDECL","B2","n-Deklination, Genitiv (des Kunden)",dict(word_class="noun",phenomenon="n_declension",case="gen"),["ART.GEN.M.DEF","NOUN.NDECL.DAT"],["NOUN.NDECL.DAT","NOUN.GEN.SG.S"],TRIG["gen"],0.35)
# ---------- VERBS: werden (Praesens, Praeteritum, Konjunktiv II, Partizipien "geworden" / "worden")
rule("VERB.WERDEN","verben","werden: wird, wurde, würde, geworden, worden",810)
WERDEN=[("PRAES","praes","A2","werden im Präsens (ich werde, er wird, wir werden)",[],["VERB.WERDEN.PRAET","VERB.WERDEN.KONJ2"],0.0),
        ("PRAET","praet","A2","werden im Präteritum (ich wurde, wir wurden)",["VERB.WERDEN.PRAES"],["VERB.WERDEN.KONJ2","VERB.WERDEN.PRAES"],0.1),
        ("PART_VOLL","part_voll","A2","Partizip „geworden“ (Er ist Arzt geworden)",["VERB.WERDEN.PRAES"],["VERB.WERDEN.PART_PASSIV","VERB.WERDEN.PRAET"],0.1),
        ("KONJ2","konj2","B1","werden im Konjunktiv II (ich würde, wir würden)",["VERB.WERDEN.PRAET"],["VERB.WERDEN.PRAET","VERB.WERDEN.PRAES"],0.2),
        ("PART_PASSIV","part_passiv","B1","Partizip „worden“ im Passiv (Das Haus ist gebaut worden)",["VERB.WERDEN.PART_VOLL"],["VERB.WERDEN.PART_VOLL","VERB.WERDEN.PRAET"],0.2)]
for code,vf,lv,title,pre,conf,w in WERDEN:
    rc(f"VERB.WERDEN.{code}","VERB.WERDEN",lv,title,dict(word_class="verb",verb_form=vf),pre,conf,[f"construction:werden_{vf}"],w)
# ---------- WORD ORDER (Satzbau): the gap is a clause, the learner orders its words (seed-only, script/grammar/order_seeds.py)
rule("WO.NEBENSATZ","satzbau","Nebensatz: Das Verb steht am Ende",910)
rule("WO.HAUPTSATZ","satzbau","Hauptsatz: Das Verb an zweiter Stelle, die Satzklammer",920)
WO=[("WO.NS.KONJ","WO.NEBENSATZ","ns_konj","A2","Verb am Ende nach dass, weil, wenn, ob, obwohl, bis …",[],["WO.V2.VORFELD"],0.1),
    ("WO.NS.WFRAGE","WO.NEBENSATZ","ns_w","B1","Indirekte Frage: Verb am Ende nach warum, wie, wann, wo, was …",["WO.NS.KONJ"],["WO.NS.KONJ"],0.15),
    ("WO.NS.VERBGRUPPE","WO.NEBENSATZ","ns_gruppe","B1","Verbgruppe im Nebensatz: … ändern müssen, … vergessen hat, … gelöscht wurde",["WO.NS.KONJ"],["WO.KLAMMER"],0.25),
    ("WO.V2.VORFELD","WO.HAUPTSATZ","v2","A2","Verb an zweiter Stelle nach Zeit, Ort oder Nebensatz am Anfang (Morgen fange ich an.)",[],["WO.NS.KONJ"],0.1),
    ("WO.KLAMMER","WO.HAUPTSATZ","klammer","A2","Satzklammer: Vorsilbe, Infinitiv oder Partizip am Ende (Ich rufe dich an.)",[],["WO.NS.VERBGRUPPE"],0.05)]
rule("WO.FRAGE","satzbau","Fragen: Wo steht das Verb?",905)
rule("WO.MITTELFELD","satzbau","Die Mitte des Satzes: nicht, Pronomen, Zeit vor Ort",930)
rule("WO.INFINITIV","satzbau","Infinitiv: zu + Infinitiv, zwei Infinitive am Ende",940)
WO+=[("WO.FRAGE.VERB","WO.FRAGE","frage","A1","Fragen: Verb auf Platz 1 (Kommst du?) oder nach dem Fragewort (Wann kommst du?)",[],["WO.V2.VORFELD"],0.0),
     ("WO.NICHT","WO.MITTELFELD","nicht","A2","Wo steht „nicht“? (Ich kann heute nicht kommen. Ich mag ihn nicht.)",[],["WO.MF.ORDER"],0.1),
     ("WO.MF.ORDER","WO.MITTELFELD","mittelfeld","B1","Reihenfolge in der Mitte: Pronomen vor Nomen, Zeit vor Ort (Ich gebe es dir morgen.)",[],["WO.NICHT"],0.2),
     ("WO.NS.RELATIV","WO.NEBENSATZ","relativ","B1","Relativsatz: Verb am Ende (der Kollege, der morgen kommt)",[],["WO.NS.KONJ"],0.15),
     ("WO.INF.ZU","WO.INFINITIV","zu_inf","B1","zu + Infinitiv am Ende (Ich habe keine Lust, heute zu kochen. Um … zu …)",[],["WO.KLAMMER"],0.15),
     ("WO.INF.ERSATZ","WO.INFINITIV","ersatzinf","B2","Zwei Infinitive am Ende (Ich habe nicht kommen können. …, dass er hat warten müssen)",["WO.NS.VERBGRUPPE"],["WO.NS.VERBGRUPPE"],0.3)]
for code,rule_id,kind,lv,title,pre,conf,w in WO:
    rc(code,rule_id,lv,title,dict(word_class="syntax",phenomenon=f"wo_{kind}"),pre,conf,[f"construction:wortstellung_{kind}"],w)
# ---------- PREPOSITIONS (Präpositionen): the gap is preposition + phrase, the learner chooses the preposition (seed-only, script/grammar/prep_seeds.py)
rule("PREP.ORT","praepositionen","Wo? Wohin? Woher? (zu Hause, nach Hause, von zu Hause)",1010)
rule("PREP.ZEIT","praepositionen","Zeit: am, im, um, seit, vor, in …",1020)
rule("PREP.VERB","praepositionen","Verb + feste Präposition (warten auf, denken an, träumen von)",1030)
rule("PREP.PRONADV","praepositionen","da- und wo-Wörter (darauf, worüber, dafür)",1040)
PREP=[("PREP.ORT.WO","PREP.ORT","ort_wo","A1","Wo? zu Hause, beim Arzt, in der Stadt, auf der Arbeit",[],["PREP.ORT.WOHIN","PREP.ORT.WOHER"],None,0.0),
      ("PREP.ORT.WOHIN","PREP.ORT","ort_wohin","A1","Wohin? nach Hause, zum Arzt, in die Stadt, nach Spanien",[],["PREP.ORT.WO","PREP.ORT.WOHER"],None,0.05),
      ("PREP.ORT.WOHER","PREP.ORT","ort_woher","A2","Woher? aus Spanien, vom Arzt, von der Arbeit",[],["PREP.ORT.WOHIN","PREP.ORT.WO"],None,0.1),
      ("PREP.ZEIT.PUNKT","PREP.ZEIT","zeit_punkt","A1","Zeitpunkt: am Montag, im Juli, um acht Uhr, zu Weihnachten",[],["PREP.ZEIT.DAUER"],None,0.0),
      ("PREP.ZEIT.DAUER","PREP.ZEIT","zeit_dauer","A2","Zeitraum: seit, vor, in, ab, bis, nach, für",[],["PREP.ZEIT.PUNKT"],None,0.15),
      ("PREP.VERB.AKK","PREP.VERB","verb_akk","A2","Verb + Präposition mit Akkusativ (warten auf, denken an, sich freuen über)",[],["PREP.VERB.DAT"],"akk",0.25),
      ("PREP.VERB.DAT","PREP.VERB","verb_dat","A2","Verb + Präposition mit Dativ (träumen von, teilnehmen an, Angst haben vor)",[],["PREP.VERB.AKK"],"dat",0.25),
      ("PREP.DA","PREP.PRONADV","da","B1","da- und wo-Wörter: darauf, daran, worüber, wofür",["PREP.VERB.AKK"],["PREP.VERB.AKK","PREP.VERB.DAT"],None,0.2)]
for code,rule_id,kind,lv,title,pre,conf,case,w in PREP:
    attrs=dict(word_class="prep",phenomenon=f"prep_{kind}")
    if case: attrs["case"]=case
    rc(code,rule_id,lv,title,attrs,pre,conf,[f"construction:praep_{kind}"],w)
# ---------- finalize: cefr propagation, weights
byc={r["code"]:r for r in rcs}
changed=True
while changed:
    changed=False
    for r in rcs:
        m=r["cefr"]
        for p in r["prerequisites"]:
            m=lvmax(m,byc[p]["cefr"])
        if m!=r["cefr"]: r["cefr"]=m; changed=True
for r in rcs:
    r["difficulty_weight"]=round(min(3.0,max(0.5,BASEW[r["cefr"]]+r.pop("_w"))),2)
for ru in rules:
    lv=[r["cefr"] for r in rcs if r["rule"]==ru["id"]]
    ru["cefr"]=min(lv,key=LV.index)
def main():
    L=["# Taxonomie: Grammatik-Themen -> Regeln -> Regelkontexte (RC). Von script/grammar/gen_taxonomy.py erzeugt; Aenderungen dort machen.","version: 1","","topics:"]
    for id_,t,pos in topics: L.append(record(dict(id=id_,title_de=t,position=pos,board=True)))
    L+=["","rules:"]
    for ru in rules: L.append(record(ru))
    L+=["","rule_contexts:"]
    for r in rcs:
        rec=dict(code=r["code"],rule=r["rule"],cefr=r["cefr"],title_de=r["title_de"],difficulty_weight=r["difficulty_weight"],parent=r["parent"],
                 prerequisites=r["prerequisites"],attrs=r["attrs"],triggers=r["triggers"],confusions=r["confusions"])
        if r.get("active") is False: rec["active"]=False
        L.append(record(rec))
    open('../../data/grammar/taxonomy.yaml','w',encoding='utf-8').write("\n".join(L)+"\n")
    from collections import Counter
    print(len(topics),len(rules),len(rcs),Counter(r["cefr"] for r in rcs))
main()
