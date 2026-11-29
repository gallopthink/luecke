import _boot
"""Seed DSL. Answers are typed by hand by the linguist; validate_seeds.py recomputes them independently."""
import yaml, os
import miniinfl as m
SEEDS = []
DROPPED = []
PLURAL_LOG = []   # (action, original sentence, new sentence or None, noun): seeds changed or dropped by the plural-naturalness rule
CASE_DE = dict(nom="Nominativ", akk="Akkusativ", dat="Dativ", gen="Genitiv")
VERBS = {v["id"]: v for v in m.LEX["verbs"]}; PREPS = {p["id"]: p for p in m.LEX["prepositions"]}
def NP(case, num, det, adj, noun):
    if ":" in det: t, l = det.split(":"); d = dict(type=t, lemma=l)
    else: d = dict(type=det)
    return dict(type="np", case=case, number=num, det=d, adj=list(adj), noun=noun)
def PERS(person, case): return dict(type="pron", pron_type="personal", person=person, case=case)
def REFL(person, case): return dict(type="pron", pron_type="reflexive", person=person, case=case)
def REL(gn, case): return dict(type="pron", pron_type="relative", gn=gn, case=case)
def POSSP(lemma, gn, case): return dict(type="pron", pron_type="possessive", lemma=lemma, gn=gn, case=case)
def DEMP(gn, case): return dict(type="pron", pron_type="demonstrative", gn=gn, case=case)
def V(i, case=None):
    v = VERBS[i]; lem = v["lemma"]
    return ("verb", i, case)
def P(i, wo=None): return ("prep", i, wo)
def C(i, text): return ("construction", i, text)
# One contrast pair per Wechselpräposition (Richtung = Akkusativ / Ort = Dativ), A1-safe words only.
WECHSEL_EX = {
    "an": ("Ich hänge das Bild an die Wand.", "Das Bild hängt an der Wand."),
    "auf": ("Ich lege das Buch auf den Tisch.", "Das Buch liegt auf dem Tisch."),
    "hinter": ("Ich stelle den Stuhl hinter den Tisch.", "Der Stuhl steht hinter dem Tisch."),
    "in": ("Ich gehe in die Küche.", "Ich bin in der Küche."),
    "neben": ("Ich stelle die Lampe neben das Sofa.", "Die Lampe steht neben dem Sofa."),
    "über": ("Ich hänge die Lampe über den Tisch.", "Die Lampe hängt über dem Tisch."),
    "unter": ("Ich lege die Tasche unter den Tisch.", "Die Tasche liegt unter dem Tisch."),
    "vor": ("Ich stelle das Auto vor das Haus.", "Das Auto steht vor dem Haus."),
    "zwischen": ("Ich stelle den Stuhl zwischen die Tische.", "Der Stuhl steht zwischen den Tischen."),
}
def wechsel_text(i, c):
    """Rule first, then which half of it THIS sentence is: the sentence itself says whether something moves to a goal or stays at a place."""
    now = "Hier steht der Satz für einen Ort, nicht für eine Bewegung zu einem Ziel: Wo? Dativ." if c == "dat" else "Hier geht es um eine Bewegung zu einem Ziel: Wohin? Akkusativ."
    return f"„{i}“ ist eine Wechselpräposition: Richtung (Wohin?) = Akkusativ, Ort (Wo?) = Dativ. {now}"
import re as _re
def norm_text(text):
    """General rule first: 'Nach „X“ steht der Dativ.' -> '„X“ verlangt den Dativ.'; verbs: '„X“ verlangt den Akkusativ: Das Objekt steht im Akkusativ.'"""
    t = text
    t = _re.sub(r"^Nach „([^“]+)“ steht der (Akkusativ|Genitiv)\.$", r"„\1“ verlangt den \2.", t)
    t = _re.sub(r"^Bei „([^“]+)“ steht der (Genitiv)( \(gehoben\))?\.$", lambda m: f"„{m[1]}“ verlangt den Genitiv{m[3] or ''}.", t)
    t = _re.sub(r"^Bei „([^“]+)“ steht das Objekt im (Akkusativ)\.$", r"„\1“ verlangt den \2: Das Objekt steht im \2.", t)
    t = _re.sub(r"^Bei „([^“]+)“ steht die Person im (Akkusativ|Dativ)\.$", r"„\1“ verlangt den \2: Die Person steht im \2.", t)
    return t
def a1_wording(text, cefr):
    """A1 learners know „braucht“, not „verlangt“."""
    return text.replace(" verlangt ", " braucht ") if cefr == "A1" else text
def trigger(t, gap):
    kind, i, x = t; c = gap["case"]
    if kind == "construction":
        return dict(kind="construction", id=i, text_de=norm_text(x))
    if kind == "prep":
        p = PREPS[i]
        if x and x not in ("wo", "wohin"): txt = x # "wo"/"wohin" only mark the direction of a Wechselpräposition seed
        elif p.get("two_way"): txt = wechsel_text(i, c)
        elif len(p["governs"]) == 1 and c in ("dat", "akk"): txt = f"„{i}“ verlangt immer den {CASE_DE[c]}."
        else: txt = f"„{i}“ verlangt den {CASE_DE[c]}."
        return dict(kind="prep", id=i, text_de=txt)
    v = VERBS[i]; lem = v["lemma"]
    role = next((g["role"] for g in v["governs"] if g["case"] == c), None)
    objs = [g for g in v["governs"] if g["case"] != "nom"]
    one = len(objs) == 1
    if role == "reflexive": txt = f"Bei „{lem}“ steht „sich“ im {CASE_DE[c]}."
    elif c == "nom": txt = f"Bei „{lem}“ steht das Subjekt im Nominativ."
    elif c == "gen": txt = f"„{lem}“ verlangt den Genitiv."
    elif one and c == "akk" and role in ("person",): txt = f"„{lem}“ verlangt immer den Akkusativ: Die Person steht im Akkusativ."
    elif one and c == "dat": txt = f"„{lem}“ verlangt immer den Dativ: Die Person steht im Dativ."
    elif one and c == "akk": txt = f"„{lem}“ verlangt immer den Akkusativ: Das Objekt steht im Akkusativ."
    elif role in ("person", "recipient", "owner", "experiencer"): txt = f"„{lem}“ hat zwei Objekte: die Person im {CASE_DE[c]}, das Objekt im Akkusativ." if c == "dat" and len(objs) > 1 else f"„{lem}“ verlangt den {CASE_DE[c]}: Die Person steht im {CASE_DE[c]}."
    else: txt = f"„{lem}“ verlangt den Akkusativ: Das Objekt steht im Akkusativ." if c == "akk" else f"„{lem}“ verlangt den {CASE_DE[c]}."
    return dict(kind="verb", id=i, text_de=txt)
def S(sent, gap, ans, trig, cefr, dom, reg="neutral", p="art", lem=(), notes=None):
    import numfix
    answers = [ans] if isinstance(ans, str) else list(ans)
    new, cue = numfix.apply(sent, gap, answers[0], cefr)
    if cue is None:   # the only number cue was a filler clause (denn/weil + bland adjective): no seed rather than an illogical one
        DROPPED.append(sent); SEEDS.append(dict(dropped=True, sentence=sent)); return   # the slot stays: seed ids never move
    import re
    new = re.sub(r"___\s+([.,!?;:])", r"___\1", new)   # kein Leerzeichen zwischen Lücke und Satzzeichen
    import plural_naturalness as pn
    new, verdict = pn.apply(new, gap, answers[0], cefr, sent)
    if verdict == "drop":   # a plural of an individuating noun ("die Chefs") without a numeral/quantifier: no seed, the slot stays so that ids never move
        DROPPED.append(sent); SEEDS.append(dict(dropped=True, sentence=sent)); return
    SEEDS.append(dict(sentence=new, gap=gap, answers=answers, trig=trig, cefr=cefr,
                      domain=dom, register=reg, primary=p, lem=list(lem), notes=notes, cue=cue, orig=sent))
