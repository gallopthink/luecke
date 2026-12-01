"""Number-forced NP frames (docs/data-formats.md sections 7 and 10).
Derives single-number frames from the hand-written skeletons in frames_src.py (old np frames, curated pools in frames_pools.py)
and adds the mass-noun skeletons below. Every NP frame has ONE gap.number and a number_cue:
  nominative: the finite verb is written into the text (verb_agreement);
  other cases: a keyed `tail` slot (by gn: m|f|n for sg, pl for pl) with a relative clause / anaphor that agrees with the gap noun (antecedent).
Each tail is verified with numcheck.check_item for every gender; nouns of a gender without a valid tail are dropped from the pool."""
import re, sys, os, copy
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import miniinfl as m, numcheck as nc, seedlib as sl
import frames_src as fs, frames_pools as fp
PRS = {"person", "role"}; PRO = {"person", "role", "organisation"}; THG = {"device", "object", "software", "vehicle"}
# tail clauses (cefr, text before the verb, verb sg, verb pl, allowed sem classes). Used ONLY as relative clauses ("der <pre> <verb>") that describe a concrete
# property of the noun. No class-free generic clause ("sehr gut", "für uns wichtig", "uns bekannt") and no "denn/weil" filler: a noun class without a
# concrete clause gets no tail (the frame drops that noun).
BANK = [
 ("A1", "nicht teuer", "ist", "sind", THG | {"food", "service", "money"}), ("A1", "sehr nett", "ist", "sind", PRS),
 ("A1", "neu hier", "ist", "sind", PRS), ("A1", "sehr schön", "ist", "sind", {"object", "device", "place", "nature", "vehicle", "food"}),
 ("A2", "uns gut", "gefällt", "gefallen", THG | {"food", "place", "nature", "service", "document"}),
 ("A2", "sehr nützlich", "ist", "sind", {"device", "object", "software", "document", "service", "process", "message", "abstract"}),
 ("A2", "schon lange im Team", "arbeitet", "arbeiten", PRS), ("A2", "viel Erfahrung", "hat", "haben", PRO),
 ("B1", "noch offen", "ist", "sind", {"document", "event", "process", "message", "service", "abstract", "money"}),
 ("B1", "viel Zeit", "braucht", "brauchen", {"process", "document", "event", "service"}),
 ("B1", "gut", "funktioniert", "funktionieren", {"device", "software", "vehicle", "service", "process"}),
 ("B1", "bald fertig", "wird", "werden", {"process", "document", "service", "message"}),
 ("B1", "gut organisiert", "ist", "sind", {"event", "process", "service", "organisation", "document"}),
 ("B2", "bald", "stattfindet", "stattfinden", {"event"}),
 # concrete, checkable properties (place, origin, time, who is affected) for the noun classes that have no personal or evaluative clause
 ("A1", "hier", "liegt", "liegen", {"object", "device", "document", "message", "food"}), ("A1", "dort", "steht", "stehen", {"object", "device", "vehicle", "place"}),
 ("A1", "gerade", "kommt", "kommen", {"vehicle", "message"}), ("A1", "hier", "wohnt", "wohnen", PRS),
 ("A2", "morgen", "beginnt", "beginnen", {"event", "process", "time"}), ("A2", "in Köln", "sitzt", "sitzen", {"organisation"}),
 ("A2", "hier", "arbeitet", "arbeiten", {"organisation"}), ("A2", "aus der Region", "kommt", "kommen", {"food"}),
 ("A2", "in der Stadt", "liegt", "liegen", {"place"}), ("A2", "seit Tagen", "anhält", "anhalten", {"nature"}),
 ("A2", "jeden Monat", "kommt", "kommen", {"money"}), ("A2", "oft", "vorkommt", "vorkommen", {"conflict", "feeling", "abstract"}),
 ("B1", "uns alle", "betrifft", "betreffen", {"abstract", "process", "conflict", "feeling", "money", "service", "document"}),
 ("B1", "gestern", "ankommt", "ankommen", {"message", "document", "vehicle"}),
]
LV = "A1 A2 B1 B2 C1".split()
NOUNS = {(n.get("id") or n["lemma"]): n for n in m.LEX["nouns"]}
VERBS = {v["id"] for v in m.LEX["verbs"]}
REL = {"m": "der", "f": "die", "n": "das", "pl": "die"}
PER = {"m": "er", "f": "sie", "n": "es", "pl": "sie"}
FN = []; PROBLEMS = []
# Legacy (work-centred) frames keep their original noun pools; the real-life layer (frames_life.py) switches MODE to use LIFE_BANK and all nouns.
LEGACY = {l.strip() for l in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "legacy_nouns.txt"), encoding="utf-8") if l.strip() and not l.startswith("#")}
MODE = {"life": False, "bank": None}
nc.LEGACY_ONLY = True
def set_life(on, bank=None):
    MODE["life"] = on; MODE["bank"] = bank; nc.LEGACY_ONLY = not on

INJECT = {"Kollege": ["Mitglied"], "Freund": ["Kind"], "Nachbar": ["Kind"], "Schüler": ["Kind"], "Mitarbeiter": ["Mitglied"]}
def inject(pool):
    out = list(pool)
    for k, v in INJECT.items():
        if k in pool:
            for x in v:
                if x not in out: out.append(x)
    return out
def plural_ok(n): return not n.get("singular_only") and n.get("plural")
def sg_ok(n): return not n.get("singular_only")

def tails_for(g, sems, cefr, number, text_fn, case, limit=5):
    low = cefr in ("A1", "A2")
    res = []
    for ent in (MODE["bank"] if MODE["life"] else BANK):
        lv, pre, vs, vp, ok = ent[:5]
        if MODE["life"] and ent[5] not in ("any", MODE.get("tone", "pos")): continue
        if LV.index(lv) > LV.index(cefr): continue
        if ok and not set(sems) <= set(ok): continue
        verb = vs if number == "sg" else vp
        t = f", {REL[g]} {pre} {verb}"   # relative clauses only: a "denn er ist sehr nett" tail claims a reason that does not exist
        e, c = nc.check_item(text_fn(t), case, number, g)
        if e: MODE.setdefault("errs", []).append((g, pre, e[0]))
        if not e: res.append(t)
        if len(res) >= limit: break
    return res

def split_text(text):
    i = text.index("___")
    head = text[:i].rstrip(); rest = text[i + 3:]
    m_ = re.match(r"^(.*?)\s*([.!?]*)\s*$", rest, re.S)
    return head, m_.group(1).strip(), m_.group(2) or "."

def emit(fid, case, number, text, trig, cefr, doms, nouns, dets, adjs, reg, direction, locked, verb=None, adj_sem_ok=True):
    nouns = [i for i in dict.fromkeys(nouns) if i in NOUNS and (MODE["life"] or i in LEGACY)]
    gap = dict(type="np", case=case, number=number, det=list(dets), adj_count=list(adjs), nouns=nouns, adj_sem_ok=adj_sem_ok)
    f = dict(id=fid)
    if verb is not None:
        e, c = nc.check_item(text, case, number, None)
        if e:
            PROBLEMS.append((fid, e[0])); return
        if len(nouns) < 5: PROBLEMS.append((fid, f"pool {len(nouns)}")); return
        f["text"] = text; f["gap"] = gap
        f["number_cue"] = dict(kind="verb_agreement", text=verb, forces=number)
    else:
        head, post, punct = split_text(text)
        low = False   # the relative clause always sits right behind its noun (never attached to a later noun)
        tpl = f"{head} ___{{tail}}" + (f" {post}" if post else "") + punct
        def text_fn(t):
            if post: t = t + ","
            return tpl.replace("{tail}", t)
        groups = {}
        gens = ["m", "f", "n"] if number == "sg" else ["pl"]
        keep = []; bygn = {}
        for g in gens:
            ns = [i for i in nouns if (NOUNS[i]["gender"] == g if number == "sg" else True)]
            if not ns: continue
            sems = sorted({NOUNS[i]["sem"][0] for i in ns})
            # one pool of clauses per semantic class; a noun keeps its place only when its class has a concrete clause (the Mock picks per noun)
            opts = []; ns_keep = []
            for sc in sems:
                o2 = tails_for(g, [sc], cefr, number, text_fn, case, limit=3)
                if o2:
                    opts += [o for o in o2 if o not in opts]; ns_keep += [i for i in ns if NOUNS[i]["sem"][0] == sc]
            ns = ns_keep
            if not opts:
                if MODE["life"]: PROBLEMS.append((fid, f"no tail gender {g}: {MODE.get('errs', [])[-2:]}"))
                MODE["errs"] = []
                continue
            bygn[g] = [t + ("," if (not low and post) else "") for t in opts]
            keep += ns
        if len(keep) < 5: PROBLEMS.append((fid, f"after tail check only {len(keep)} nouns")); return
        gap["nouns"] = keep
        f["text"] = tpl; f["slots"] = {"tail": bygn}; f["gap"] = gap
        f["number_cue"] = dict(kind="antecedent", slot="tail", forces=number)
    f["trigger"] = trig; f["cefr"] = cefr; f["domains"] = list(doms); f["register"] = reg
    f["case_locked"] = locked; f["direction"] = direction
    FN.append(f)

# ------------------------------------------------------------------ derived from the old skeletons
def old_np():
    out = []
    for f in fs.F:
        if f["gap"]["type"] != "np": continue
        f = copy.deepcopy(f)
        P = fp.P.get(f["id"])
        out.append((f, P))
    return out

def derive():
    for f, P in old_np():
        fid = f["id"]; g = f["gap"]; case = g["case"]
        base = fid[:-3]  # strip .01
        pool_all = inject(P or [])
        sg_pool = [i for i in pool_all if i in NOUNS and sg_ok(NOUNS[i])]
        pl_pool = [i for i in pool_all if i in NOUNS and plural_ok(NOUNS[i])]
        mass_pool = [i for i in pool_all if i in NOUNS and NOUNS[i].get("singular_only")]
        reg = f["register"]; cefr = f["cefr"]; doms = f["domains"]; trig = f["trigger"]
        strong = fid.endswith(".strong.01")
        # determiner sets
        if strong:
            dsg = dpl = ["none"]; adjs = [1, 2]
        else:
            sg_det = ["def", "indef", "neg", "poss", "dem"]; pl_det = ["def", "neg", "poss", "dem", "none"] if case != "gen" else ["def", "neg", "poss", "dem"]
            if fid in fp.NO_NEG: sg_det = [x for x in sg_det if x != "neg"]; pl_det = [x for x in pl_det if x != "neg"]
            if fid in fp.NO_POSS: sg_det = [x for x in sg_det if x != "poss"]; pl_det = [x for x in pl_det if x != "poss"]
            if g["det"] == ["indef", "neg", "def", "poss"]: pass
            dsg, dpl = sg_det, pl_det
            adjs = list(g["adj_count"])
            if fid.startswith("nom.sein.rolle"): dsg = list(g["det"]); adjs = list(g["adj_count"])
        verbslot = f.get("slots", {}).get("v")
        sgonly = fid in fp.SG_ONLY or fid.startswith("nom.sein.rolle")
        if case == "nom":
            if fid.startswith("nom.sein.rolle"):
                emit(fid[:-3] + ".sg." + fid[-2:], case, "sg", f["text"], trig, cefr, doms, sg_pool, dsg, adjs, reg, f["direction"], f["case_locked"], verb="ist")
                continue
            vs, vp = verbslot["sg"], verbslot["pl"]
            emit(base + ".sg.01", case, "sg", f["text"].replace("{v}", vs), trig, cefr, doms, sg_pool, dsg, adjs, reg, None, True, verb=vs)
            emit(base + ".pl.01", case, "pl", f["text"].replace("{v}", vp), trig, cefr, doms, pl_pool, dpl, adjs, reg, None, True, verb=vp)
            continue
        txt = f["text"]
        if strong:
            emit(base + ".pl.01", case, "pl", txt, trig, cefr, doms, pl_pool, ["none"], [1, 2], reg, f["direction"], f["case_locked"])
            emit(base + ".mass.01", case, "sg", txt, trig, cefr, doms, mass_pool, ["none"], [1, 2], reg, f["direction"], f["case_locked"])
            continue
        if fid not in fp.PL_ONLY:
            emit(base + ".sg.01", case, "sg", txt, trig, cefr, doms, sg_pool, dsg, adjs, reg, f["direction"], f["case_locked"])
        if not sgonly:
            emit(base + ".pl.01", case, "pl", txt, trig, cefr, doms, pl_pool, dpl, adjs, reg, f["direction"], f["case_locked"])
        if case == "gen" and not sgonly:
            emit(base + ".strong.pl.01", case, "pl", txt, trig, max(cefr, "B2", key=LV.index), doms, pl_pool, ["none"], [1, 2], "formal", f["direction"], f["case_locked"])

# ------------------------------------------------------------------ mass-noun skeletons (new)
FOODM = "Käse Kaffee Reis Milch Gemüse Obst Wasser Eis Frühstück"
WEATH = "Regen Schnee Sonne Hitze Kälte Wetter Klima"
STRESS = "Stress Lärm Verkehr Arbeitsbelastung Müll Plastik Armut Grippe Fieber Burnout"
WORKM = "Feedback Lob Unterstützung Hilfe Anerkennung Verantwortung Engagement Zusammenarbeit Kommunikation Personal Wissen Erholung Pflege Bildung Technik Datenschutz Nachhaltigkeit Klimaschutz"
SOFTM = "Internet Strom Software Technik Post Geld Bargeld"
def TT(kind, i, case, text):
    if kind == "verb" and i in VERBS: return sl.trigger(("verb", i, None), dict(case=case))
    if kind == "prep": return sl.trigger(("prep", i, text or None), dict(case=case))
    return dict(kind="construction", id=i, text_de=text)
SUBJ = dict(kind="construction", id="subjekt", text_de="Das Subjekt steht im Nominativ.")
# (id, case, text, trigger, pool, cefr, domains, register, verb-for-nom)
MASS = [
 # nominative
 ("nom.liegen.mass.01", "nom", "Im Kühlschrank liegt ___ .", SUBJ, FOODM, "A1", ["essen", "alltag"], "neutral", "liegt"),
 ("nom.schmecken.mass.01", "nom", "In der Kantine schmeckt ___ heute besonders gut.", SUBJ, FOODM, "A2", ["essen", "arbeit_buero"], "neutral", "schmeckt"),
 ("nom.bereit.mass.01", "nom", "Im Pausenraum steht ___ bereit.", SUBJ, FOODM + " Software", "A2", ["arbeit_buero", "essen", "arbeit_team"], "neutral", "steht"),
 ("nom.wichtig.mass.01", "nom", "Im Moment ist ___ sehr wichtig.", SUBJ, WORKM, "B1", ["arbeit_team", "arbeit_projekt", "arbeit_feedback"], "neutral", "ist"),
 ("nom.fehlen.mass.01", "nom", "Im Team fehlt ___ .", TT("verb", "fehlen", "nom", "Das Subjekt steht im Nominativ."), "Feedback Lob Unterstützung Hilfe Anerkennung Personal Geld Wissen Engagement Zusammenarbeit Kommunikation", "B1", ["arbeit_team", "arbeit_feedback", "arbeit_projekt"], "neutral", "fehlt"),
 ("nom.angesagt.mass.01", "nom", "Für das Wochenende ist ___ angesagt.", SUBJ, "Regen Schnee Hitze Kälte Wetter Sonne", "A2", ["natur", "reisen", "freizeit"], "neutral", "ist"),
 ("nom.herrscht.mass.01", "nom", "Im Büro herrscht oft ___ .", SUBJ, "Stress Lärm Hitze Kälte Arbeitsbelastung Verkehr", "B1", ["arbeit_buero", "arbeit_gesundheit"], "neutral", "herrscht"),
 ("nom.nimmt.mass.01", "nom", "In der Stadt nimmt ___ jedes Jahr zu.", SUBJ, "Verkehr Lärm Armut Müll Plastik Stress Hitze", "B1", ["stadt", "umwelt", "gesellschaft"], "neutral", "nimmt"),
 ("nom.funktioniert.mass.01", "nom", "Seit gestern funktioniert ___ nicht mehr.", SUBJ, "Internet Strom Software Technik Kommunikation Zusammenarbeit", "A2", ["arbeit_it", "tech"], "neutral", "funktioniert"),
 ("nom.noetig.mass.01", "nom", "Für den Erfolg ist ___ nötig.", SUBJ, WORKM, "B1", ["arbeit_projekt", "arbeit_team"], "neutral", "ist"),
 ("nom.wird.mass.01", "nom", "Seit dem Umzug wird ___ immer wichtiger.", SUBJ, "Datenschutz Nachhaltigkeit Klimaschutz Technik Bildung Kommunikation Zusammenarbeit Pflege Erholung Gesundheit", "B1", ["arbeit_recht", "arbeit_nachhaltigkeit", "gesellschaft"], "neutral", "wird"),
 ("nom.kommt.mass.01", "nom", "Am Montag kommt ___ aus dem Süden.", SUBJ, "Regen Schnee Hitze Kälte Sonne Wetter", "A2", ["natur", "reisen"], "neutral", "kommt"),
 # accusative
 ("akk.gibt.mass.01", "akk", "Heute gibt es ___ .", TT("construction", "es_gibt", "akk", "Nach „es gibt“ steht der Akkusativ."), FOODM, "B1", ["essen", "reisen", "alltag"], "neutral", None),
 ("akk.brauchen.mass.01", "akk", "Im Büro brauchen wir ___ .", TT("verb", "brauchen", "akk", ""), "Unterstützung Feedback Personal Strom Internet Geld Hilfe Software Wissen Lob Kommunikation", "A2", ["arbeit_buero", "arbeit_projekt", "arbeit_it"], "neutral", None),
 ("akk.moegen.mass.01", "akk", "Am Morgen mag ich ___ .", TT("verb", "mögen", "akk", ""), FOODM + " Musik Sport", "A1", ["essen", "alltag", "freizeit"], "neutral", None),
 ("akk.einkaufen.mass.01", "akk", "Am Samstag kaufen wir ___ ein.", TT("construction", "einkaufen", "akk", "Bei „einkaufen“ steht das Objekt im Akkusativ."), FOODM, "A1", ["einkauf", "essen"], "neutral", None),
 ("akk.vermeiden.mass.01", "akk", "Die Firma vermeidet ___ .", TT("verb", "vermeiden", "akk", ""), "Müll Plastik Stress Lärm Verkehr Armut Burnout", "B1", ["arbeit_nachhaltigkeit", "umwelt", "arbeit_gesundheit"], "neutral", None),
 ("akk.brauchen.erholung.mass.01", "akk", "Nach der Arbeit brauche ich ___ .", TT("verb", "brauchen", "akk", ""), "Schlaf Sport Erholung Yoga Musik Wasser", "A2", ["alltag", "freizeit", "gesundheit"], "neutral", None),
 ("akk.bekommen.mass.01", "akk", "Dabei bekommen wir ___ .", TT("construction", "bekommen", "akk", "Bei „bekommen“ steht das Objekt im Akkusativ."), "Feedback Lob Unterstützung Hilfe Anerkennung", "B1", ["arbeit_feedback", "arbeit_team"], "neutral", None),
 ("akk.foerdern.mass.01", "akk", "Wir fördern ___ im Unternehmen.", TT("construction", "fördern", "akk", "Bei „fördern“ steht das Objekt im Akkusativ."), "Zusammenarbeit Kommunikation Gleichberechtigung Integration Bildung Nachhaltigkeit Forschung Klimaschutz Naturschutz", "B2", ["arbeit_team", "arbeit_nachhaltigkeit", "gesellschaft"], "neutral", None),
 ("akk.schuetzen.mass.01", "akk", "Wir schützen ___ gemeinsam.", TT("verb", "schützen", "akk", ""), "Klima Umwelt Artenvielfalt Wasser Gesundheit", "B1", ["stadt", "umwelt", "natur"], "neutral", None),
 ("akk.geniessen.mass.01", "akk", "Im Urlaub genießen wir ___ .", TT("construction", "genießen", "akk", "Bei „genießen“ steht das Objekt im Akkusativ."), "Sonne Schnee Wetter Musik Frühstück Eis Kaffee Sport", "A2", ["reisen", "freizeit"], "neutral", None),
 ("akk.sparen.mass.01", "akk", "Mit der neuen Anlage spart die Firma ___ .", TT("construction", "sparen", "akk", "Bei „sparen“ steht das Objekt im Akkusativ."), "Strom Geld Wasser Plastik Müll", "B1", ["arbeit_nachhaltigkeit", "arbeit_finanzen", "umwelt"], "neutral", None),
 ("akk.lieben.mass.01", "akk", "Die Kinder lieben ___ .", TT("construction", "lieben", "akk", "Bei „lieben“ steht das Objekt im Akkusativ."), "Eis Schnee Musik Sport Obst Käse Reis Gemüse Fußball", "A1", ["familie", "freizeit", "essen"], "neutral", None),
 ("akk.ohne.mass.01", "akk", "Ohne ___ können wir nicht arbeiten.", TT("prep", "ohne", "akk", ""), "Strom Internet Software Geld Unterstützung Kaffee Personal Technik", "A2", ["arbeit_it", "arbeit_buero", "arbeit_homeoffice"], "neutral", None),
 ("akk.gegen.mass.01", "akk", "Die Stadt kämpft gegen ___ .", TT("prep", "gegen", "akk", ""), "Lärm Armut Müll Plastik Verkehr Klimawandel Stress Hitze", "B1", ["stadt", "gesellschaft", "umwelt"], "neutral", None),
 ("akk.fuer.mass.01", "akk", "Wir sammeln Geld für ___ .", TT("prep", "für", "akk", ""), "Naturschutz Klimaschutz Bildung Forschung Pflege Integration Kinderbetreuung Gleichberechtigung", "B1", ["gesellschaft", "umwelt", "arbeit_nachhaltigkeit"], "neutral", None),
 # dative
 ("dat.mit.mass.01", "dat", "Mit ___ fühle ich mich besser.", TT("prep", "mit", "dat", ""), "Kaffee Sport Yoga Musik Sonne Frühstück", "A2", ["alltag", "freizeit", "essen"], "neutral", None),
 ("dat.bei.mass.01", "dat", "Bei ___ bleibe ich lieber zu Hause.", TT("prep", "bei", "dat", ""), "Regen Schnee Hitze Kälte Fieber Grippe Lärm Wetter", "A2", ["gesundheit", "natur", "alltag"], "neutral", None),
 ("dat.nach.mass.01", "dat", "Nach ___ fühle ich mich fit.", TT("prep", "nach", "dat", ""), "Sport Yoga Schlaf Erholung Kaffee Frühstück", "A2", ["gesundheit", "alltag", "freizeit"], "neutral", None),
 ("dat.von.mass.01", "dat", "Wir profitieren von ___ .", TT("prep", "von", "dat", ""), "Nachfrage Unterstützung Forschung Technik Bildung Zusammenarbeit Solarenergie Gleitzeit Kommunikation", "B2", ["arbeit_projekt", "arbeit_finanzen", "arbeit_nachhaltigkeit"], "neutral", None),
 ("dat.vertrauen.mass.01", "dat", "Wir vertrauen ___ .", TT("verb", "vertrauen", "dat", ""), "Technik Forschung Politik Software Wissen Bildung Internet", "B2", ["arbeit_projekt", "gesellschaft", "wissenschaft"], "neutral", None),
 ("dat.seit.mass.01", "dat", "Seit ___ arbeite ich zufriedener.", TT("prep", "seit", "dat", ""), "Gleitzeit Teilzeit Unterstützung Hilfe Yoga Erholung Anerkennung Pflege", "B1", ["arbeit_homeoffice", "arbeit_team", "arbeit_gesundheit"], "neutral", None),
 ("dat.mit.hilfe.mass.01", "dat", "Mit ___ kommen wir weiter.", TT("prep", "mit", "dat", ""), "Unterstützung Hilfe Zusammenarbeit Kommunikation Engagement Feedback Technik Wissen", "B1", ["arbeit_team", "arbeit_projekt"], "neutral", None),
 ("dat.bei.unterstuetzen.mass.01", "dat", "Die IT unterstützt uns bei ___ .", TT("prep", "bei", "dat", ""), "Kommunikation Zusammenarbeit Datenschutz Software Technik Forschung Pflege Mülltrennung", "B1", ["arbeit_it", "arbeit_projekt", "tech"], "neutral", None),
 ("dat.nach.suchen.mass.01", "dat", "Seit Monaten suchen wir nach ___ .", TT("prep", "nach", "dat", ""), "Personal Hilfe Unterstützung Erholung Geld Anerkennung Wissen", "B1", ["arbeit_team", "arbeit_bewerbung", "arbeit_finanzen"], "neutral", None),
 ("dat.vor.schuetzen.mass.01", "dat", "Wir schützen uns vor ___ .", TT("prep", "vor", "dat", "„schützen vor“ ist eine feste Verbindung: „vor“ steht hier immer mit dem Dativ, auch wenn es keinen Ort gibt. Merke: Feste Verbindungen mit „vor“ stehen immer mit dem Dativ (Angst haben vor, warnen vor, sich fürchten vor). Es gibt keine Ausnahme."), "Hitze Kälte Regen Schnee Lärm Stress Burnout Grippe", "B1", ["gesundheit", "natur", "arbeit_gesundheit"], "neutral", None),
 ("dat.unter.leiden.mass.01", "dat", "Viele Menschen leiden unter ___ .", TT("prep", "unter", "dat", "„leiden unter“ ist eine feste Verbindung: „unter“ steht hier immer mit dem Dativ, auch wenn es keinen Ort gibt. Merke: Feste Verbindungen mit „unter“ stehen immer mit dem Dativ (leiden unter, verstehen unter). Es gibt keine Ausnahme."), "Stress Lärm Hitze Kälte Armut Burnout Arbeitsbelastung Fieber Grippe", "B1", ["gesundheit", "gesellschaft", "arbeit_gesundheit"], "neutral", None),
 ("dat.an.arbeiten.mass.01", "dat", "Das Team arbeitet an ___ .", TT("prep", "an", "dat", "„arbeiten an“ ist eine feste Verbindung: „an“ steht hier immer mit dem Dativ, auch wenn es keinen Ort gibt. Faustregel für „an“: Akkusativ, wenn sich Gedanken oder Worte auf etwas richten (denken an, sich erinnern an, glauben an, sich gewöhnen an, sich wenden an). Dativ bei Tätigkeit, Teilnahme, Zweifel oder Ursache (arbeiten an, teilnehmen an, zweifeln an, leiden an, sterben an)."), "Software Technik Forschung Integration Nachhaltigkeit Kommunikation Gleichberechtigung Mülltrennung", "B2", ["arbeit_projekt", "arbeit_it", "arbeit_nachhaltigkeit"], "neutral", None),
 ("dat.aus.mass.01", "dat", "Wir gewinnen Wärme aus ___ .", TT("prep", "aus", "dat", ""), "Wasser Sonne Solarenergie Müll Strom", "B2", ["arbeit_nachhaltigkeit", "umwelt", "natur"], "neutral", None),
 ("dat.zu.mass.01", "dat", "Zu ___ trinke ich gern etwas.", TT("prep", "zu", "dat", ""), "Frühstück Käse Reis Gemüse Obst Eis", "A2", ["essen", "alltag"], "neutral", None),
 # genitive
 ("gen.wegen.mass.02", "gen", "Wegen ___ bleibt das Büro geschlossen.", TT("prep", "wegen", "gen", ""), "Schnee Regen Hitze Kälte Wetter Grippe Lärm", "B1", ["arbeit_buero", "natur", "gesundheit"], "neutral", None),
 ("gen.trotz.mass.02", "gen", "Trotz ___ erreicht das Team sein Ziel.", TT("prep", "trotz", "gen", ""), "Stress Lärm Arbeitsbelastung Kälte Hitze Regen Fieber", "B2", ["arbeit_projekt", "arbeit_gesundheit"], "neutral", None),
 ("gen.aufgrund.mass.02", "gen", "Aufgrund ___ bleibt die Brücke gesperrt.", TT("prep", "aufgrund", "gen", ""), "Schnee Regen Wetter Hitze Verkehr Lärm", "B2", ["stadt", "natur", "mobilitaet"], "formal", None),
 ("gen.waehrend.mass.02", "gen", "Während ___ bleiben wir drinnen.", TT("prep", "während", "gen", ""), "Regen Schnee Hitze Kälte Unterricht", "B2", ["natur", "bildung", "alltag"], "neutral", None),
 ("gen.angesichts.mass.02", "gen", "Angesichts ___ steigen die Preise weiter.", TT("prep", "angesichts", "gen", ""), "Nachfrage Armut Klimawandel Arbeitsbelastung Verkehr Hitze", "C1", ["arbeit_finanzen", "gesellschaft", "geld"], "formal", None),
 ("gen.infolge.mass.02", "gen", "Infolge ___ fällt der Strom aus.", TT("prep", "infolge", "gen", ""), "Regen Schnee Hitze Kälte Wetter Lärm", "C1", ["stadt", "natur", "arbeit_it"], "formal", None),
 ("gen.zugunsten.mass.02", "gen", "Zugunsten ___ verzichtet die Firma auf Gewinn.", TT("prep", "zugunsten", "gen", ""), "Nachhaltigkeit Klimaschutz Naturschutz Gesundheit Umwelt Bildung Gleichberechtigung Erholung", "C1", ["arbeit_nachhaltigkeit", "umwelt"], "formal", None),
 ("gen.hinsichtlich.mass.02", "gen", "Hinsichtlich ___ gibt es noch offene Fragen.", TT("prep", "hinsichtlich", "gen", ""), "Haftung Vertraulichkeit Datenschutz Geheimhaltung Verantwortung Kommunikation", "C1", ["arbeit_recht", "arbeit_projekt"], "formal", None),
 ("gen.bezueglich.mass.02", "gen", "Bezüglich ___ melden wir uns bald bei Ihnen.", TT("prep", "bezüglich", "gen", ""), "Haftung Vertraulichkeit Datenschutz Geheimhaltung Pflege Gleitzeit Teilzeit", "C1", ["arbeit_recht", "arbeit_kunden", "behoerde"], "formal", None),
 ("gen.statt.mass.02", "gen", "Statt ___ nehmen wir heute etwas anderes.", TT("prep", "statt", "gen", ""), "Kaffee Wasser Milch Käse Reis Obst Gemüse", "B2", ["essen", "alltag"], "formal", None),
 ("gen.innerhalb.mass.02", "gen", "Innerhalb ___ bleibt das Büro leer.", TT("prep", "innerhalb", "gen", ""), "Gleitzeit Teilzeit Unterricht Arbeitsalltag Zukunft", "C1", ["arbeit_buero", "arbeit_team"], "formal", None),
 ("gen.anlaesslich.mass.02", "gen", "Anlässlich ___ lädt die Firma zu einem Fest ein.", TT("prep", "anlässlich", "gen", ""), "Nachhaltigkeit Klimaschutz Naturschutz Gleichberechtigung Integration Bildung Forschung", "C1", ["arbeit_nachhaltigkeit", "gesellschaft"], "formal", None),
 ("gen.wegen.mass.03", "gen", "Wegen ___ fehlt heute viel Personal.", TT("prep", "wegen", "gen", ""), "Grippe Fieber Burnout Stress Schnee Regen Verkehr", "B1", ["arbeit_team", "arbeit_gesundheit"], "neutral", None),
]
def mass():  # noqa
    for fid, case, text, trig, pool_s, cefr, doms, reg, verb in MASS:
        nouns = pool_s.split()
        miss = [x for x in nouns if x not in NOUNS or not NOUNS[x].get("singular_only")]
        nouns = [x for x in nouns if x in NOUNS and NOUNS[x].get("singular_only")]
        if miss: PROBLEMS.append((fid, f"dropped from pool (not a singular_only noun): {miss}"))
        emit(fid, case, "sg", text, trig, cefr, doms, nouns, ["none"], [1, 2], reg, None, True, verb=verb)


# ------------------------------------------------------------------ additional standard skeletons (sg + pl variants)
WORKP2 = "Kollege Kollegin Mitarbeiter Mitarbeiterin Kunde Kundin Praktikant Praktikantin Chef Chefin Teamleiter Teamleiterin Berater Beraterin Assistent Assistentin Bewerber Bewerberin Kandidat Kandidatin Entwickler Entwicklerin Experte Expertin Referent Referentin Mitglied Student Studentin Lieferant Patient Patientin Nachbar Nachbarin Freund Freundin Kind Architekt Architektin Fotograf Fotografin Jurist Juristin Journalist Journalistin Spezialist Psychologe Psychologin Biologe Biologin"
THINGS = "Buch Heft Handy Papier Blatt Ladegerät Tablet Telefon Formular Dokument Protokoll Paket Schlüssel Kabel Brief Foto Laptop Ordner Stift Tasse Glas Kalender"
HANG = "Bild Uhr Foto Lampe Kalender Whiteboard Regal Karte Plan"
VEHI = "Auto Bus Zug Fahrrad E-Bike Roller Dienstwagen Elektroauto Straßenbahn U-Bahn"
RUN = "Projekt Programm Kurs Veranstaltung Meeting Seminar Training Test Update Experiment Film Festival Schulung Workshop Ausstellung"
MISS = "Papier Drucker Stuhl Schlüssel Beamer Kabel Tisch Ordner Lampe Mitarbeiter Kollege Kollegin Stift Passwort Formular Protokoll Handy Laptop"
FITS = "Termin Treffen Datum Zeit Besprechung Angebot Lösung Preis Idee Plan"
LASTS = "Besprechung Meeting Sitzung Seminar Training Schulung Treffen Kurs Konferenz Prüfung Reise Flug Workshop Präsentation Vorlesung Umzug"
COSTS = "Laptop Handy Auto Ticket Zimmer Kurs Seminar Wohnung Reise Fahrrad Buch Haus Hotel Brille Flug"
def TV(i, case, text=None):
    if i in VERBS: return sl.trigger(("verb", i, None), dict(case=case))
    return dict(kind="construction", id=i, text_de=text or f"Bei „{i}“ steht das Objekt im Akkusativ.")
OBJA = lambda v: f"Bei „{v}“ steht das Objekt im Akkusativ."
GENATTR_ = dict(kind="construction", id="genitivattribut", text_de="Die Lücke gehört zum Nomen davor und sagt, wessen es ist (von wem oder wovon). Ein Nomen, das so zu einem anderen Nomen gehört, steht im Genitiv.")
# (base id, case, text ({v} for nominative verb pair), verb pair or None, trigger, pool, cefr, domains, register, number flags)
STD = [
 ("nom.liegen.tisch", "nom", "Auf dem Tisch {v} ___ .", ("liegt", "liegen"), SUBJ, THINGS, "A1", ["arbeit_buero", "alltag", "wohnen"], "neutral"),
 ("nom.haengen.wand", "nom", "An der Wand {v} ___ .", ("hängt", "hängen"), SUBJ, HANG, "A2", ["wohnen", "arbeit_buero", "kultur"], "neutral"),
 ("nom.stehen.haus", "nom", "Vor dem Haus {v} ___ .", ("steht", "stehen"), SUBJ, VEHI, "A1", ["mobilitaet", "wohnen", "alltag"], "neutral"),
 ("nom.laufen.projekt", "nom", "Seit Montag {v} ___ .", ("läuft", "laufen"), SUBJ, RUN, "A2", ["arbeit_projekt", "kultur", "bildung"], "neutral"),
 ("nom.fehlen.buero", "nom", "Im Büro {v} ___ schon seit Tagen.", ("fehlt", "fehlen"), TV("fehlen", "nom", "Das Subjekt steht im Nominativ."), MISS, "A2", ["arbeit_buero", "arbeit_it", "arbeit_team"], "neutral"),
 ("nom.passen.termin", "nom", "Am Montag {v} ___ gut.", ("passt", "passen"), TV("passen", "nom", "Das Subjekt steht im Nominativ."), FITS, "A2", ["arbeit_meeting", "arbeit_kunden", "arbeit_projekt"], "neutral"),
 ("nom.dauern.event", "nom", "Heute {v} ___ besonders lange.", ("dauert", "dauern"), SUBJ, LASTS, "A2", ["arbeit_meeting", "reisen", "bildung"], "neutral"),
 ("nom.kosten.preis", "nom", "Im Moment {v} ___ viel Geld.", ("kostet", "kosten"), SUBJ, COSTS, "A2", ["geld", "einkauf", "reisen"], "neutral"),
 # accusative persons / things
 ("akk.einstellen.team", "akk", "Im Mai stellen wir ___ ein.", None, TV("einstellen", "akk"), WORKP2, "A2", ["arbeit_bewerbung", "arbeit_team"], "neutral"),
 ("akk.begleiten.person", "akk", "Am Freitag begleiten wir ___ nach Hause.", None, TV("begleiten", "akk"), WORKP2 + " Gast", "A2", ["arbeit_kunden", "familie", "reisen"], "neutral"),
 ("akk.ueberzeugen.person", "akk", "Mit guten Argumenten überzeugen wir ___ .", None, TV("überzeugen", "akk"), WORKP2, "B1", ["arbeit_kunden", "arbeit_projekt"], "neutral"),
 ("akk.ueberzeugen.vortrag", "akk", "Mit seinem Vortrag hat er ___ gestern überzeugt.", None, TV("überzeugen", "akk"), WORKP2, "B1", ['arbeit_meeting', 'arbeit_kunden'], "neutral"),
 ("akk.ueberzeugen.preis", "akk", "Der günstige Preis hat ___ am Ende überzeugt.", None, TV("überzeugen", "akk"), WORKP2, "B1", ['arbeit_kunden', 'einkauf'], "neutral"),
 ("akk.ueberzeugen.noch", "akk", "Wir müssen ___ erst noch überzeugen.", None, TV("überzeugen", "akk"), WORKP2, "B1", ['arbeit_projekt', 'arbeit_team'], "neutral"),
 ("akk.ueberzeugen.davon", "akk", "Kannst du ___ davon überzeugen, dass sich das lohnt?", None, TV("überzeugen", "akk"), WORKP2, "B1", ['arbeit_kunden', 'arbeit_team'], "neutral"),
 ("akk.ueberzeugen.idee", "akk", "Die neue Idee hat ___ sofort überzeugt.", None, TV("überzeugen", "akk"), WORKP2, "B1", ['arbeit_projekt', 'arbeit_meeting'], "neutral"),
 ("akk.ueberzeugen.verkauf", "akk", "Der Verkäufer wollte ___ vom Preis überzeugen.", None, TV("überzeugen", "akk"), WORKP2, "B1", ['einkauf', 'arbeit_kunden'], "neutral"),
 ("akk.vermissen.person", "akk", "Im Urlaub vermissen wir ___ sehr.", None, TV("vermissen", "akk"), WORKP2 + " Mutter Vater Bruder Schwester", "B1", ["familie", "arbeit_team", "reisen"], "neutral"),
 ("akk.bewerten.kriterien", "akk", "Nach klaren Kriterien bewerten wir ___ .", None, TV("bewerten", "akk"), "Bewerber Bewerberin Kandidat Kandidatin Angebot Vorschlag Lösung Projekt Konzept Idee Präsentation Mitarbeiter Mitarbeiterin Lieferant", "B1", ["arbeit_bewerbung", "arbeit_projekt", "arbeit_feedback"], "formal"),
 ("akk.begruessen.gast", "akk", "Zum Auftakt begrüßen wir ___ herzlich.", None, TV("begrüßen", "akk", OBJA("begrüßen")), WORKP2 + " Gast Team", "A2", ["arbeit_meeting", "arbeit_team"], "neutral"),
 ("akk.loben.person", "akk", "Vor dem Team loben wir ___ .", None, TV("loben", "akk", OBJA("loben")), WORKP2 + " Team", "B1", ["arbeit_feedback", "arbeit_team"], "neutral"),
 ("akk.waehlen.verein", "akk", "Im Herbst wählen wir ___ .", None, TV("wählen", "akk", OBJA("wählen")), "Vorsitzender Chef Chefin Kandidat Kandidatin Politiker Politikerin Teamleiter Teamleiterin Sprecher Sprecherin Vertreter Vertreterin Präsident Präsidentin Betriebsrat Leiter Leiterin Bürgermeister Bürgermeisterin", "B1", ["gesellschaft", "arbeit_team"], "neutral"),
 ("akk.mitnehmen.reise", "akk", "Auf die Reise nehmen wir ___ mit.", None, TV("mitnehmen", "akk", OBJA("mitnehmen")), "Koffer Rucksack Tasche Laptop Handy Buch Kamera Regenschirm Jacke Kind Freund Freundin Fahrrad Tablet Ladegerät", "A2", ["reisen", "freizeit", "alltag"], "neutral"),
 # dative persons
 ("dat.vertrauen.person", "dat", "Im Team vertrauen wir ___ vollkommen.", None, TV("vertrauen", "dat"), WORKP2, "B1", ["arbeit_team", "arbeit_projekt"], "neutral"),
 ("dat.zustimmen.person", "dat", "Bei der Abstimmung stimmen wir ___ zu.", None, TV("zustimmen", "dat"), WORKP2 + " Team", "B1", ["arbeit_meeting", "arbeit_team", "gesellschaft"], "neutral"),
 ("dat.begegnen.person", "dat", "Jeden Morgen begegnen wir ___ .", None, TV("begegnen", "dat"), WORKP2 + " Nachbar Nachbarin", "B1", ["arbeit_buero", "alltag", "arbeit_team"], "neutral"),
 ("dat.widersprechen.person", "dat", "In der Diskussion widersprechen wir ___ nicht.", None, TV("widersprechen", "dat"), WORKP2, "B2", ["arbeit_meeting", "arbeit_team", "gesellschaft"], "neutral"),
 ("dat.zuhoeren.person", "dat", "In der Pause hören wir ___ gern zu.", None, TV("zuhören", "dat"), WORKP2 + " Lehrer Lehrerin", "A2", ["arbeit_team", "bildung", "alltag"], "neutral"),
 ("dat.imponieren.person", "dat", "Mit seiner Arbeit imponiert er ___ sehr.", None, TV("imponieren", "dat"), WORKP2, "B2", ["arbeit_feedback", "arbeit_team"], "neutral"),
 ("dat.helfen.kollegen", "dat", "Am Montag helfen wir ___ bei der Arbeit.", None, TV("helfen", "dat"), WORKP2, "A1", ["arbeit_team", "arbeit_buero"], "neutral"),
 ("dat.antworten.mail", "dat", "Heute antworten wir ___ per E-Mail.", None, TV("antworten", "dat"), WORKP2, "A2", ["arbeit_kunden", "arbeit_homeoffice"], "neutral"),
 ("dat.schenken.person", "dat", "Zum Abschied schenken wir ___ ein Buch.", None, TV("schenken", "dat"), WORKP2 + " Nachbar Nachbarin Freund Freundin", "A1", ["arbeit_team", "familie", "freizeit"], "neutral"),
 ("dat.folgen.person", "dat", "Auf dem Weg nach Hause folgen wir ___ .", None, TV("folgen", "dat"), WORKP2 + " Gast", "A2", ["mobilitaet", "arbeit_kunden", "reisen"], "neutral"),
 ("dat.gehoeren.sachen", "dat", "Der Schlüssel gehört ___ .", None, TV("gehören", "dat"), WORKP2 + " Nachbar Nachbarin", "A2", ["arbeit_buero", "alltag", "wohnen"], "neutral"),
 ("dat.liefern.kunden", "dat", "Bis Freitag liefern wir ___ die Ware.", None, TV("liefern", "dat"), WORKP2 + " Kunde Kundin", "B1", ["arbeit_kunden", "handel"], "neutral"),
 ("dat.empfehlen.person", "dat", "Dabei empfehlen wir ___ einen Termin.", None, TV("empfehlen", "dat"), WORKP2, "B1", ["arbeit_kunden", "gesundheit"], "neutral"),
 ("dat.mitteilen.person", "dat", "Per Brief teilen wir ___ das Ergebnis mit.", None, TV("mitteilen", "dat"), WORKP2, "B1", ["arbeit_bewerbung", "behoerde"], "neutral"),
 ("dat.raten.person", "dat", "In dieser Lage raten wir ___ zur Ruhe.", None, TV("raten", "dat"), WORKP2, "B1", ["arbeit_team", "gesundheit"], "neutral"),
 ("dat.glauben.person", "dat", "Bei dieser Frage glauben wir ___ nicht.", None, TV("glauben", "dat"), WORKP2, "B1", ["arbeit_meeting", "gesellschaft"], "neutral"),
 ("dat.absagen.person", "dat", "Wegen der Krankheit sagen wir ___ ab.", None, TV("absagen", "dat"), WORKP2, "B1", ["arbeit_kunden", "arbeit_meeting"], "neutral"),
 ("dat.erlauben.person", "dat", "Im Homeoffice erlauben wir ___ flexible Zeiten.", None, TV("erlauben", "dat"), WORKP2, "B1", ["arbeit_homeoffice", "arbeit_team"], "neutral"),
 ("dat.versprechen.person", "dat", "Vor dem ganzen Team versprechen wir ___ mehr Zeit.", None, TV("versprechen", "dat"), WORKP2, "B1", ["arbeit_team", "arbeit_feedback"], "neutral"),
 ("dat.vorschlagen.person", "dat", "Im Meeting schlagen wir ___ einen neuen Plan vor.", None, TV("vorschlagen", "dat"), WORKP2, "B1", ["arbeit_meeting", "arbeit_projekt"], "neutral"),
 ("dat.ueberweisen.person", "dat", "Am Monatsende überweisen wir ___ das Gehalt.", None, TV("überweisen", "dat"), WORKP2, "B1", ["arbeit_finanzen", "geld"], "neutral"),
 ("akk.informieren.person", "akk", "Per E-Mail informieren wir ___ über den Termin.", None, TV("informieren", "akk"), WORKP2 + " Kunde Kundin", "B1", ["arbeit_kunden", "arbeit_meeting"], "neutral"),
 ("akk.einladen.person", "akk", "Zur Feier laden wir ___ herzlich ein.", None, TV("einladen", "akk"), WORKP2 + " Gast Freund Freundin", "B1", ["arbeit_team", "freizeit"], "neutral"),
 ("akk.unterstuetzen.person", "akk", "Im neuen Projekt unterstützen wir ___ gern.", None, TV("unterstützen", "akk"), WORKP2, "B1", ["arbeit_projekt", "arbeit_team"], "neutral"),
 ("akk.beraten.person", "akk", "Bei der Wahl beraten wir ___ persönlich.", None, TV("beraten", "akk"), WORKP2 + " Kunde Kundin", "B1", ["arbeit_kunden", "gesundheit"], "neutral"),
 ("akk.motivieren.person", "akk", "Mit klaren Zielen motivieren wir ___ .", None, TV("motivieren", "akk"), WORKP2, "B1", ["arbeit_team", "arbeit_feedback"], "neutral"),
 ("akk.ernennen.person", "akk", "Zum Jahresende ernennen wir ___ zur Leitung.", None, TV("ernennen", "akk"), WORKP2, "B2", ["arbeit_team", "arbeit_projekt"], "neutral"),
 ("gen.attr.rolle", "gen", "Die Rolle ___ ist im Projekt klar definiert.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_projekt", "arbeit_feedback"], "neutral"),
 ("gen.attr.leistung", "gen", "Die Leistung ___ verdient Anerkennung.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_projekt", "arbeit_feedback"], "neutral"),
 ("gen.attr.verantwortung", "gen", "Die Verantwortung ___ wächst mit der Zeit.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_projekt", "arbeit_feedback"], "neutral"),
 ("gen.attr.einfluss", "gen", "Der Einfluss ___ ist im Team deutlich spürbar.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_projekt", "arbeit_feedback"], "neutral"),
 ("gen.attr.kritik", "gen", "Die Kritik ___ wurde ernst genommen.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_projekt", "arbeit_feedback"], "neutral"),
 ("gen.attr.ruf", "gen", "Der Ruf ___ hat sich in diesem Jahr verbessert.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_projekt", "arbeit_feedback"], "neutral"),
 ("gen.attr.ziel", "gen", "Das Ziel ___ ist im Plan klar beschrieben.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_projekt", "arbeit_feedback"], "neutral"),
 ("gen.attr.beitrag", "gen", "Der Beitrag ___ wird im Bericht erwähnt.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_projekt", "arbeit_feedback"], "neutral"),
 ("gen.attr.erfolg", "gen", "Der Erfolg ___ freut das ganze Team.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_feedback", "gesellschaft"], "neutral"),
 ("gen.attr.verhalten", "gen", "Das Verhalten ___ wird im Gespräch angesprochen.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_feedback", "gesellschaft"], "neutral"),
 ("gen.attr.kompetenz", "gen", "Die Kompetenz ___ ist unbestritten.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_feedback", "gesellschaft"], "neutral"),
 ("gen.attr.situation", "gen", "Die Situation ___ ist im Moment schwierig.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_feedback", "gesellschaft"], "neutral"),
 ("nom.warten.empfang", "nom", "Am Empfang {v} ___ schon.", ("wartet", "warten"), SUBJ, WORKP2 + " Gast Nachbar Nachbarin", "A2", ["arbeit_buero", "arbeit_kunden"], "neutral"),
 ("nom.wohnen.haus", "nom", "Im Haus {v} ___ seit Jahren.", ("wohnt", "wohnen"), SUBJ, WORKP2 + " Nachbar Nachbarin Student Studentin", "A2", ["wohnen", "alltag"], "neutral"),
 ("akk.sehen.umlaut", "akk", "Im Park sehen wir ___ .", None, TV("sehen", "akk"), "Baum Vogel Wald Garten Haus Zug Mann Platz", "A1", ["freizeit", "wohnen", "alltag"], "neutral"),
 ("akk.kaufen.umlaut", "akk", "Im Laden kaufen wir ___ .", None, TV("kaufen", "akk"), "Stuhl Schrank Rucksack Mantel Buch Glas", "A1", ["einkauf", "wohnen", "alltag"], "neutral"),
 ("nom.stehen.umlaut", "nom", "Im Garten {v} ___ .", ("steht", "stehen"), SUBJ, "Baum Stuhl Haus Schrank Zug Mann", "A1", ["wohnen", "freizeit", "alltag"], "neutral"),
 ("akk.brauchen.umlaut", "akk", "Für das Büro brauchen wir ___ .", None, TV("brauchen", "akk"), "Stuhl Schrank Rucksack Buch Glas Haus Platz", "A1", ["arbeit_buero", "wohnen", "alltag"], "neutral"),
 ("nom.kommen.umlaut", "nom", "Am Bahnhof {v} ___ an.", ("kommt", "kommen"), SUBJ, "Zug Mann Vater Bruder Sohn Tochter Mutter Gast Freund", "A1", ["mobilitaet", "familie", "reisen"], "neutral"),
 ("akk.suchen.umlaut", "akk", "Im Möbelhaus suchen wir ___ .", None, TV("suchen", "akk"), "Stuhl Schrank Rucksack Mantel Buch Glas Haus Zug", "A1", ["einkauf", "wohnen", "alltag"], "neutral"),
 ("akk.besuchen.umlaut", "akk", "Am Sonntag besuchen wir ___ .", None, TV("besuchen", "akk"), "Mutter Vater Bruder Sohn Tochter Mann Gast Freund Kind", "A1", ["familie", "freizeit", "alltag"], "neutral"),
 # genitive attributes with persons
 ("gen.attr.gehalt", "gen", "Das Gehalt ___ wird im Mai erhöht.", None, GENATTR_, WORKP2, "B1", ["arbeit_finanzen", "arbeit_team"], "neutral"),
 ("gen.attr.meinung", "gen", "Die Meinung ___ ist uns wichtig.", None, GENATTR_, WORKP2, "B1", ["arbeit_team", "arbeit_feedback"], "neutral"),
 ("gen.attr.name", "gen", "Der Name ___ steht auf der Liste.", None, GENATTR_, WORKP2, "B1", ["arbeit_bewerbung", "arbeit_team", "behoerde"], "neutral"),
 ("gen.attr.arbeit", "gen", "Der Fleiß ___ wird oft gelobt.", None, GENATTR_, WORKP2, "B1", ["arbeit_feedback", "arbeit_team"], "neutral"),
 ("gen.attr.buero", "gen", "Das Büro ___ liegt im zweiten Stock.", None, GENATTR_, WORKP2, "B1", ["arbeit_buero", "arbeit_team"], "neutral"),
 ("gen.attr.entscheidung", "gen", "Die Entscheidung ___ überrascht uns alle.", None, GENATTR_, WORKP2, "B2", ["arbeit_projekt", "arbeit_team", "gesellschaft"], "neutral"),
 ("gen.attr.vorschlag", "gen", "Der Vorschlag ___ klingt gut.", None, GENATTR_, WORKP2, "B1", ["arbeit_meeting", "arbeit_projekt"], "neutral"),
 ("gen.attr.aufgabe", "gen", "Die Aufgabe ___ ist klar.", None, GENATTR_, WORKP2, "B1", ["arbeit_team", "arbeit_projekt"], "neutral"),
 ("gen.attr.idee", "gen", "Die Idee ___ gefällt uns allen.", None, GENATTR_, WORKP2, "B1", ["arbeit_projekt", "arbeit_meeting"], "neutral"),
 ("gen.attr.erfahrung", "gen", "Die Erfahrung ___ hilft dem ganzen Team.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_projekt"], "neutral"),
 ("gen.attr.telefon", "gen", "Das Telefon ___ klingelt ständig.", None, GENATTR_, WORKP2, "B1", ["arbeit_buero", "arbeit_kunden"], "neutral"),
]

def std():
    for base, case, text, vp, trig, pool_s, cefr, doms, reg in STD:
        pool_all = inject([x for x in pool_s.split() if x in NOUNS])
        sg_pool = [i for i in pool_all if sg_ok(NOUNS[i])]; pl_pool = [i for i in pool_all if plural_ok(NOUNS[i])]
        sg_det = ["def", "indef", "neg", "poss", "dem"]
        pl_det = ["def", "neg", "poss", "dem", "none"] if case != "gen" else ["def", "neg", "poss", "dem"]
        if vp:
            emit(base + ".sg.01", case, "sg", text.replace("{v}", vp[0]), trig, cefr, doms, sg_pool, sg_det, [0, 1, 2], reg, None, True, verb=vp[0])
            emit(base + ".pl.01", case, "pl", text.replace("{v}", vp[1]), trig, cefr, doms, pl_pool, pl_det, [0, 1, 2], reg, None, True, verb=vp[1])
        else:
            emit(base + ".sg.01", case, "sg", text, trig, cefr, doms, sg_pool, sg_det, [0, 1, 2], reg, None, True)
            emit(base + ".pl.01", case, "pl", text, trig, cefr, doms, pl_pool, pl_det, [0, 1, 2], reg, None, True)
            if case == "gen":
                emit(base + ".strong.pl.01", case, "pl", text, trig, max(cefr, "B2", key=LV.index), doms, pl_pool, ["none"], [1, 2], "formal", None, True)

# more mass frames (m / n focused)
MASS2 = [
 ("nom.helfen.pause.mass.01", "nom", "In der Pause hilft ___ am besten.", SUBJ, "Kaffee Sport Schlaf Yoga Wasser Obst Eis Frühstück Gemüse Musik", "A2", ["arbeit_buero", "gesundheit", "alltag"], "neutral", "hilft"),
 ("nom.helfen.arbeit.mass.01", "nom", "Bei der Arbeit hilft ___ immer.", SUBJ, "Feedback Lob Wissen Engagement Personal Sport Datenschutz Schlaf Kaffee Unterstützung", "B1", ["arbeit_team", "arbeit_projekt", "arbeit_feedback"], "neutral", "hilft"),
 ("nom.stoeren.buero.mass.01", "nom", "Im Büro stört ___ viele Kollegen.", SUBJ, "Lärm Stress Hitze Kälte Verkehr Plastik Müll Wetter", "B1", ["arbeit_buero", "arbeit_gesundheit"], "neutral", "stört"),
 ("nom.gefallen.winter.mass.01", "nom", "Im Winter gefällt mir ___ besonders.", TV("gefallen", "nom", "Das Subjekt steht im Nominativ."), "Schnee Wetter Eis Frühstück Obst Kaffee Yoga Musik Sport", "A2", ["natur", "freizeit", "alltag"], "neutral", "gefällt"),
 ("nom.wichtig.gesund.mass.01", "nom", "Für die Gesundheit ist ___ wichtig.", SUBJ, "Sport Schlaf Yoga Obst Gemüse Wasser Erholung Ernährung Gesundheit Milch", "A2", ["gesundheit", "essen", "alltag"], "neutral", "ist"),
 ("akk.moegen.winter.mass.01", "akk", "Im Winter mögen die Kinder ___ .", TV("mögen", "akk"), "Schnee Eis Obst Käse Reis Gemüse Fußball Sport Musik", "A1", ["familie", "freizeit", "essen"], "neutral", None),
 ("akk.anbieten.kantine.mass.01", "akk", "Die Kantine bietet ___ an.", TV("anbieten", "akk"), "Kaffee Obst Gemüse Käse Reis Frühstück Eis Milch Wasser Yoga Sport", "A2", ["arbeit_buero", "essen", "arbeit_team"], "neutral", None),
 ("akk.verbrauchen.mass.01", "akk", "Die Firma verbraucht jedes Jahr ___ .", TV("verbrauchen", "akk", OBJA("verbrauchen")), "Strom Wasser Plastik Geld Papier Müll Bargeld", "B1", ["arbeit_nachhaltigkeit", "arbeit_finanzen", "umwelt"], "neutral", None),
 ("akk.brauchen.unfall.mass.01", "akk", "Nach dem Unfall braucht er ___ .", TV("brauchen", "akk"), "Hilfe Unterstützung Schlaf Erholung Pflege Geld Wissen Anerkennung", "B1", ["gesundheit", "arbeit_gesundheit"], "neutral", None),
 ("akk.erwarten.kunden.mass.01", "akk", "Die Kunden erwarten ___ .", TV("erwarten", "akk", OBJA("erwarten")), "Feedback Lob Datenschutz Vertraulichkeit Nachhaltigkeit Kommunikation Unterstützung Hilfe Personal Wissen", "B1", ["arbeit_kunden", "handel"], "neutral", None),
 ("dat.zufrieden.mass.01", "dat", "Mit ___ sind wir sehr zufrieden.", TT("prep", "mit", "dat", ""), "Feedback Lob Personal Datenschutz Unterricht Internet Frühstück Wetter Kaffee Engagement", "B1", ["arbeit_team", "bildung", "reisen"], "neutral", None),
 ("dat.von.beschwerde.mass.01", "dat", "Von ___ bekomme ich Kopfschmerzen.", TT("prep", "von", "dat", ""), "Lärm Stress Kaffee Verkehr Hitze Kälte Sport", "A2", ["gesundheit", "alltag"], "neutral", None),
 ("gen.trotz.stimmung.mass.02", "gen", "Trotz ___ bleibt die Stimmung gut.", TT("prep", "trotz", "gen", ""), "Wetter Fieber Stress Lärm Regen Schnee Kälte Hitze Arbeitsbelastung", "B2", ["arbeit_team", "alltag"], "neutral", None),
 ("gen.wegen.fest.mass.02", "gen", "Wegen ___ musste das Fest ausfallen.", TT("prep", "wegen", "gen", ""), "Wetter Fieber Regen Schnee Hitze Kälte Grippe", "B1", ["freizeit", "natur", "gesundheit"], "neutral", None),
 ("gen.mangels.mass.02", "gen", "Mangels ___ bleibt die Stelle offen.", dict(kind="construction", id="mangels", text_de="Nach „mangels“ steht der Genitiv."), "Personal Geld Wissen Engagement Feedback Nachfrage Unterstützung Anerkennung", "C1", ["arbeit_bewerbung", "arbeit_finanzen", "arbeit_team"], "formal", None),
 ("gen.aufgrund.zug.mass.02", "gen", "Aufgrund ___ ist der Zug verspätet.", TT("prep", "aufgrund", "gen", ""), "Wetter Schnee Regen Hitze Kälte Verkehr Lärm", "B2", ["mobilitaet", "reisen", "natur"], "formal", None),
]
def mass2():
    for fid, case, text, trig, pool_s, cefr, doms, reg, verb in MASS2:
        nouns = [x for x in pool_s.split() if x in NOUNS and NOUNS[x].get("singular_only")]
        emit(fid, case, "sg", text, trig, cefr, doms, nouns, ["none"], [1, 2], reg, None, True, verb=verb)


# round 3: more mass-noun frames (ADJ.*.STRONG in B1/C1) and B1 nominative skeletons
def CX(i, case, text): return dict(kind="construction", id=i, text_de=text)
GENT = lambda w: CX(w, "gen", f"Nach „{w}“ steht der Genitiv.")
MASS3 = [
 ("nom.sinken.mass.01", "nom", "Im Sommer sinkt ___ deutlich.", SUBJ, "Nachfrage Verkehr Lärm Stress Armut Müll Hitze Kälte Arbeitsbelastung", "B1", ["stadt", "arbeit_finanzen", "umwelt"], "neutral", "sinkt"),
 ("nom.steigen.mass.01", "nom", "Seit Jahren steigt ___ .", SUBJ, "Nachfrage Verkehr Lärm Armut Stress Müll Plastik Hitze Arbeitsbelastung", "B1", ["gesellschaft", "stadt", "arbeit_finanzen"], "neutral", "steigt"),
 ("nom.gelten.mass.01", "nom", "In unserer Firma gilt ___ als wichtig.", SUBJ, "Datenschutz Nachhaltigkeit Kommunikation Zusammenarbeit Bildung Gesundheit Erholung Pflege", "B1", ["arbeit_team", "arbeit_recht", "arbeit_nachhaltigkeit"], "neutral", "gilt"),
 ("nom.lohnen.mass.01", "nom", "Auf lange Sicht lohnt sich ___ .", SUBJ, "Bildung Technik Forschung Klimaschutz Naturschutz Nachhaltigkeit Wissen Pflege Erholung", "B1", ["arbeit_projekt", "gesellschaft", "arbeit_nachhaltigkeit"], "neutral", "lohnt"),
 ("nom.zunehmen.mass.01", "nom", "Im Herbst nimmt ___ wieder zu.", SUBJ, "Verkehr Lärm Stress Nachfrage Arbeitsbelastung Regen Kälte Grippe Fieber", "B1", ["natur", "stadt", "gesundheit"], "neutral", "nimmt"),
 ("akk.reduzieren.mass.01", "akk", "Die Stadt will ___ reduzieren.", CX("reduzieren", "akk", "Bei „reduzieren“ steht das Objekt im Akkusativ."), "Verkehr Lärm Müll Plastik Stress Strom Armut Arbeitsbelastung", "B1", ["stadt", "umwelt", "arbeit_nachhaltigkeit"], "neutral", None),
 ("akk.testen.mass.01", "akk", "Im Labor testen wir ___ .", CX("testen", "akk", "Bei „testen“ steht das Objekt im Akkusativ."), "Wasser Milch Käse Kaffee Reis Obst Gemüse Software", "B1", ["bildung", "essen", "arbeit_it"], "neutral", None),
 ("akk.spueren.mass.01", "akk", "Im Winter spüren wir ___ besonders stark.", CX("spüren", "akk", "Bei „spüren“ steht das Objekt im Akkusativ."), "Kälte Hitze Stress Lärm Schnee Regen Müdigkeit", "B1", ["natur", "gesundheit", "alltag"], "neutral", None),
 ("akk.verbessern.mass.01", "akk", "Wir wollen ___ verbessern.", CX("verbessern", "akk", "Bei „verbessern“ steht das Objekt im Akkusativ."), "Kommunikation Zusammenarbeit Bildung Pflege Technik Software Internet Datenschutz", "B1", ["arbeit_team", "arbeit_projekt", "arbeit_it"], "neutral", None),
 ("akk.kritisieren.mass.01", "akk", "Viele Menschen kritisieren ___ .", CX("kritisieren", "akk", "Bei „kritisieren“ steht das Objekt im Akkusativ."), "Verkehr Lärm Armut Müll Plastik Stress Politik Arbeitsbelastung", "B1", ["gesellschaft", "stadt", "medien"], "neutral", None),
 ("akk.erleben.mass.01", "akk", "Im Urlaub erleben wir oft ___ .", CX("erleben", "akk", "Bei „erleben“ steht das Objekt im Akkusativ."), "Sonne Regen Schnee Hitze Kälte Wetter Ruhe", "B1", ["reisen", "natur", "freizeit"], "neutral", None),
 ("dat.mit.entspannen.mass.01", "dat", "Mit ___ entspanne ich mich am Abend.", TT("prep", "mit", "dat", ""), "Musik Yoga Sport Sonne Schlaf Erholung Ruhe", "B1", ["freizeit", "gesundheit", "alltag"], "neutral", None),
 ("dat.bei.helfen.mass.01", "dat", "Bei ___ hilft uns die Software.", TT("prep", "bei", "dat", ""), "Datenschutz Kommunikation Zusammenarbeit Planung Pflege Forschung", "B1", ["arbeit_it", "arbeit_projekt", "arbeit_recht"], "neutral", None),
 ("dat.aus.bestehen.mass.01", "dat", "Das Frühstück besteht aus ___ .", TT("prep", "aus", "dat", ""), "Obst Käse Reis Gemüse Milch Wasser Kaffee Eis", "B1", ["essen", "reisen", "alltag"], "neutral", None),
 ("dat.mit.arbeiten.mass.01", "dat", "Mit ___ arbeiten wir effizienter.", TT("prep", "mit", "dat", ""), "Software Technik Internet Wissen Strom Kommunikation Zusammenarbeit", "B1", ["arbeit_it", "arbeit_projekt", "tech"], "neutral", None),
 ("dat.nach.fragen.mass.01", "dat", "Viele Kunden fragen nach ___ .", TT("prep", "nach", "dat", ""), "Unterstützung Hilfe Datenschutz Nachhaltigkeit Personal Feedback Pflege", "B1", ["arbeit_kunden", "arbeit_recht", "handel"], "neutral", None),
 ("gen.dank.mass.02", "gen", "Dank ___ endete das Projekt rechtzeitig.", GENT("dank"), "Unterstützung Hilfe Engagement Zusammenarbeit Technik Forschung Kommunikation Software", "C1", ["arbeit_projekt", "arbeit_team"], "formal", None),
 ("gen.seitens.mass.02", "gen", "Seitens ___ gibt es keine Einwände.", GENT("seitens"), "Personal Politik Forschung Technik Bildung Datenschutz", "C1", ["arbeit_recht", "arbeit_projekt", "behoerde"], "formal", None),
 ("gen.mithilfe.mass.02", "gen", "Mithilfe ___ lässt sich der Verbrauch senken.", GENT("mithilfe"), "Software Technik Forschung Internet Wissen Solarenergie", "C1", ["arbeit_nachhaltigkeit", "arbeit_it", "tech"], "formal", None),
 ("gen.zwecks.mass.02", "gen", "Zwecks ___ trifft sich das Team am Montag.", GENT("zwecks"), "Kommunikation Zusammenarbeit Datenschutz Integration Forschung Bildung Planung", "C1", ["arbeit_team", "arbeit_meeting"], "formal", None),
 ("gen.ungeachtet.mass.02", "gen", "Ungeachtet ___ arbeiten wir weiter.", GENT("ungeachtet"), "Kälte Hitze Regen Schnee Stress Lärm Arbeitsbelastung Wetter", "C1", ["arbeit_projekt", "natur"], "formal", None),
 ("gen.ausserhalb.mass.02", "gen", "Außerhalb ___ ist das Büro leer.", GENT("außerhalb"), "Gleitzeit Teilzeit Unterricht Arbeitsalltag", "C1", ["arbeit_buero", "arbeit_team"], "formal", None),
 ("gen.aufgrund.c1.mass.02", "gen", "Aufgrund ___ muss die Firma Personal abbauen.", TT("prep", "aufgrund", "gen", ""), "Nachfrage Armut Arbeitsbelastung Klimawandel Stress Verkehr Hitze", "C1", ["arbeit_finanzen", "gesellschaft"], "formal", None),
 ("gen.infolge.c1.mass.02", "gen", "Infolge ___ steigt die Zahl der Krankmeldungen.", TT("prep", "infolge", "gen", ""), "Stress Lärm Arbeitsbelastung Grippe Hitze Kälte Burnout", "C1", ["arbeit_gesundheit", "gesundheit"], "formal", None),
]
MASS3 += [
 ("akk.foerdern.mass.02", "akk", "Die Stadt unterstützt mit Geld ___ .", CX("unterstützen", "akk", "Bei „unterstützen“ steht das Objekt im Akkusativ."), "Forschung Bildung Pflege Technik Integration Kultur Nachhaltigkeit Kommunikation Software", "B1", ["gesellschaft", "stadt"], "neutral", None),
 ("akk.kritisieren.mass.02", "akk", "Im Gespräch kritisiert der Chef ___ .", CX("kritisieren", "akk", "Bei „kritisieren“ steht das Objekt im Akkusativ."), "Kommunikation Planung Software Technik Zusammenarbeit Arbeitsbelastung Hitze Kälte", "B1", ["arbeit_feedback", "arbeit_team"], "neutral", None),
 ("akk.einsparen.mass.02", "akk", "Mit neuen Fenstern sparen wir ___ ein.", CX("einsparen", "akk", "Bei „einsparen“ steht das Objekt im Akkusativ."), "Energie Wärme Heizung Milch Zeit Hitze Kälte Software Technik Hilfe", "B1", ["arbeit_nachhaltigkeit", "wohnen"], "neutral", None),
 ("akk.anbauen.mass.02", "akk", "Auf dem Land bauen die Leute ___ an.", CX("anbauen", "akk", "Bei „anbauen“ steht das Objekt im Akkusativ."), "Obst Gemüse Reis Kaffee Käse Milch Wasser", "B1", ["natur", "essen"], "neutral", None),
 ("akk.ertragen.mass.02", "akk", "Im Büro ertrage ich ___ nicht.", CX("ertragen", "akk", "Bei „ertragen“ steht das Objekt im Akkusativ."), "Lärm Stress Verkehr Hitze Kälte Müll Regen Schnee", "B2", ["arbeit_buero", "arbeit_gesundheit"], "neutral", None),
 ("gen.mangels.c1.mass.02", "gen", "Mangels ___ musste die Sitzung ausfallen.", GENT("mangels"), "Lärm Verkehr Stress Regen Schnee Kaffee Reis Käse Müll", "C1", ["arbeit_meeting", "arbeit_team"], "formal", None),
 ("gen.infolge.c1b.mass.02", "gen", "Infolge ___ blieb der Verkehr stehen.", GENT("infolge"), "Regen Schnee Lärm Stress Müll Verkehr", "C1", ["stadt", "mobilitaet"], "formal", None),
 ("gen.angesichts.c1b.mass.02", "gen", "Angesichts ___ ändert die Stadt ihre Pläne.", GENT("angesichts"), "Verkehr Lärm Müll Regen Schnee Stress Reis", "C1", ["stadt", "gesellschaft"], "formal", None),
 ("akk.sparen.mass.02", "akk", "Im Büro sparen wir künftig ___ .", CX("sparen", "akk", "Bei „sparen“ steht das Objekt im Akkusativ."), "Strom Papier Wasser Geld Plastik Müll Zeit Energie", "B1", ["arbeit_nachhaltigkeit", "arbeit_buero"], "neutral", None),
 ("akk.trinken.mass.02", "akk", "Nach dem Sport trinke ich gern ___ .", TV("trinken", "akk"), "Wasser Milch Kaffee Tee Saft Eis Obst", "B1", ["gesundheit", "essen"], "neutral", None),
 ("akk.verlangen.mass.02", "akk", "Die Kunden verlangen heute ___ .", CX("verlangen", "akk", "Bei „verlangen“ steht das Objekt im Akkusativ."), "Qualität Hilfe Unterstützung Feedback Datenschutz Nachhaltigkeit Sicherheit Service", "B1", ["arbeit_kunden", "handel"], "neutral", None),
 ("nom.vorhanden.mass.01", "nom", "Im Lager ist noch ___ vorhanden.", SUBJ, "Wasser Papier Obst Gemüse Käse Milch Reis Eis Material Personal", "B1", ["arbeit_buero", "handel"], "neutral", "ist"),
 ("nom.schaden.mass.01", "nom", "In der Stadt schadet ___ der Gesundheit.", SUBJ, "Lärm Verkehr Stress Hitze Kälte Müll Plastik Staub", "B1", ["gesundheit", "stadt"], "neutral", "schadet"),
 ("gen.ungeachtet.c1.mass.02", "gen", "Ungeachtet ___ sinkt die Zahl der Anfragen.", GENT("ungeachtet"), "Wissen Wetter Obst Wasser Personal Eis Internet", "C1", ["arbeit_kunden", "gesellschaft"], "formal", None),
 ("gen.wegen.c1.mass.02", "gen", "Wegen ___ musste die Firma Kosten senken.", TT("prep", "wegen", "gen", ""), "Personal Wissen Wetter Wasser Eis Internet Obst", "C1", ["arbeit_finanzen", "arbeit_projekt"], "formal", None),
 ("gen.trotz.c1.mass.02", "gen", "Trotz ___ blieb das Ergebnis gut.", TT("prep", "trotz", "gen", ""), "Personal Wissen Wetter Wasser Internet Eis Obst", "C1", ["arbeit_projekt", "arbeit_feedback"], "formal", None),
 ("gen.waehrend.c1.mass.02", "gen", "Während ___ bleibt das Büro geöffnet.", TT("prep", "während", "gen", ""), "Wetter Personal Eis Unterricht Internet Wissen", "C1", ["arbeit_buero", "alltag"], "formal", None),

 ("akk.vermindern.mass.01", "akk", "Mit Filtern vermindert die Stadt ___ .", CX("vermindern", "akk", "Bei „vermindern“ steht das Objekt im Akkusativ."), "Lärm Verkehr Müll Plastik Stress Hitze Staub", "B1", ["stadt", "umwelt"], "neutral", None),
 ("akk.nachfragen.mass.01", "akk", "Viele Kunden erwarten heute ___ .", CX("erwarten", "akk", "Bei „erwarten“ steht das Objekt im Akkusativ."), "Datenschutz Nachhaltigkeit Unterstützung Hilfe Qualität Feedback Technik Software Internet", "B1", ["arbeit_kunden", "handel"], "neutral", None),
 ("akk.liefern.mass.01", "akk", "Spanien liefert ___ für ganz Deutschland.", CX("liefern", "akk", "Bei „liefern“ steht das Objekt im Akkusativ."), "Obst Gemüse Käse Milch Reis Wasser Strom Kaffee", "B1", ["essen", "handel", "natur"], "neutral", None),
 ("akk.vertragen.mass.01", "akk", "Im Sommer vertrage ich ___ nicht gut.", CX("vertragen", "akk", "Bei „vertragen“ steht das Objekt im Akkusativ."), "Hitze Kälte Lärm Stress Käse Milch Kaffee Obst", "B1", ["gesundheit", "essen", "alltag"], "neutral", None),
 ("akk.verursachen.mass.01", "akk", "Der Bau verursacht ___ in der ganzen Straße.", CX("verursachen", "akk", "Bei „verursachen“ steht das Objekt im Akkusativ."), "Lärm Verkehr Müll Stress Staub Armut", "B2", ["stadt", "wohnen"], "neutral", None),
 ("dat.mit.kochen.mass.01", "dat", "Mit ___ kochen wir am liebsten.", TT("prep", "mit", "dat", ""), "Käse Reis Gemüse Milch Obst Wasser Kaffee", "B1", ["essen", "alltag"], "neutral", None),
 ("dat.bei.leiden.mass.01", "dat", "Bei ___ arbeiten wir im Homeoffice.", TT("prep", "bei", "dat", ""), "Schnee Regen Hitze Kälte Lärm Wetter Verkehr Fieber", "B1", ["arbeit_homeoffice", "natur"], "neutral", None),
 ("dat.fuehren.mass.01", "dat", "Zu ___ führt oft falsche Planung.", TT("prep", "zu", "dat", ""), "Stress Lärm Verkehr Müll Armut Burnout Arbeitsbelastung Fieber", "B1", ["arbeit_projekt", "arbeit_gesundheit"], "neutral", None),
 ("akk.gewoehnen.mass.01", "akk", "Wir gewöhnen uns langsam an ___ .", TT("prep", "an", "akk", "„sich gewöhnen an“ ist eine feste Verbindung: „an“ steht hier immer mit dem Akkusativ, auch wenn es keine Richtung gibt. Faustregel für „an“: Akkusativ, wenn sich Gedanken oder Worte auf etwas richten (denken an, sich erinnern an, glauben an, sich gewöhnen an, sich wenden an). Dativ bei Tätigkeit, Teilnahme, Zweifel oder Ursache (arbeiten an, teilnehmen an, zweifeln an, leiden an, sterben an)."), "Lärm Hitze Kälte Verkehr Stress Wetter Schnee Software", "B1", ["alltag", "stadt"], "neutral", None),
 ("gen.angesichts.c1.mass.02", "gen", "Angesichts ___ bleibt die Lage ruhig.", GENT("angesichts"), "Wetter Personal Wissen Wasser Internet Eis Obst Gemüse", "C1", ["gesellschaft", "natur"], "formal", None),
 ("gen.vorbehaltlich.mass.02", "gen", "Vorbehaltlich ___ beginnt das Projekt im Mai.", GENT("vorbehaltlich"), "Personal Geld Wissen Wasser Wetter Internet Eis", "C1", ["arbeit_projekt", "arbeit_finanzen"], "formal", None),
 ("gen.abseits.mass.02", "gen", "Abseits ___ bleibt viel zu tun.", GENT("abseits"), "Wetter Personal Obst Wasser Eis Gemüse Internet Wissen", "C1", ["arbeit_projekt", "gesellschaft"], "formal", None),
 ("gen.anstelle.mass.02", "gen", "Anstelle ___ wählen wir eine einfache Lösung.", GENT("anstelle"), "Personal Wissen Wasser Wetter Eis Obst Gemüse Internet", "C1", ["arbeit_projekt", "arbeit_finanzen"], "formal", None),

 ("nom.kosten.mass.01", "nom", "Im Alltag kostet ___ viel Geld.", SUBJ, "Strom Wasser Plastik Verkehr Kaffee Obst Käse Internet Software Technik", "B1", ["geld", "alltag"], "neutral", "kostet"),
 ("nom.helfen.mass.02", "nom", "Im Winter hilft ___ besonders gut.", SUBJ, "Sonne Sport Yoga Schlaf Erholung Obst Wasser Musik Wärme Milch", "B1", ["gesundheit", "alltag"], "neutral", "hilft"),
 ("nom.entstehen.mass.01", "nom", "Beim Bau entsteht ___ .", SUBJ, "Lärm Müll Stress Verkehr Plastik Staub Hitze", "B1", ["stadt", "umwelt", "arbeit_gesundheit"], "neutral", "entsteht"),
 ("nom.wachsen.mass.01", "nom", "In der Region wächst ___ .", SUBJ, "Obst Gemüse Reis Käse Verkehr Armut Nachfrage Bildung Wissen", "B1", ["natur", "gesellschaft", "arbeit_finanzen"], "neutral", "wächst"),
 ("nom.reichen.mass.01", "nom", "Für uns alle reicht ___ nicht.", SUBJ, "Milch Wasser Kaffee Obst Gemüse Käse Reis Geld Hilfe Strom Zeit", "B1", ["essen", "geld", "alltag"], "neutral", "reicht"),
 ("nom.beginnen.mass.01", "nom", "Am Nachmittag beginnt ___ .", SUBJ, "Regen Schnee Unterricht Frühstück Sport Yoga Training", "B1", ["natur", "bildung", "alltag"], "neutral", "beginnt"),
]
def mass3():
    for fid, case, text, trig, pool_s, cefr, doms, reg, verb in MASS3:
        nouns = [x for x in pool_s.split() if x in NOUNS and NOUNS[x].get("singular_only")]
        emit(fid, case, "sg", text, trig, cefr, doms, nouns, ["none"], [1, 2], reg, None, True, verb=verb)
# every weak masculine that fits a person slot, not the same eleven: the learner has to meet the n-Deklination on many words
WEAK_ = "Kunde Kollege Nachbar Praktikant Student Kandidat Experte Assistent Herr Patient Lieferant Dozent Referent Architekt Fotograf Jurist Journalist Spezialist Psychologe Biologe Präsident Neffe"
# weak masculines of everyday life outside the office (street, travel, university, witnesses)
WEAK_LIFE = "Nachbar Junge Herr Mensch Polizist Pilot Tourist Zeuge Kommilitone Franzose Fotograf Student Neffe Architekt"
STD3C = [
 ("nom.antworten.b1", "nom", "Auf die Anfrage {v} ___ sofort.", ("antwortet", "antworten"), SUBJ, WORKP2, "B1", ["arbeit_kunden", "arbeit_homeoffice"], "neutral"),
 ("nom.beschweren.b1", "nom", "Am Telefon {v} sich ___ über die Lieferung.", ("beschwert", "beschweren"), SUBJ, "Kunde Kundin Patient Patientin Nachbar Nachbarin Gast", "B1", ["arbeit_kunden", "einkauf"], "neutral"),
 ("nom.ankommen.b1b", "nom", "Zur Besprechung {v} ___ pünktlich.", ("erscheint", "erscheinen"), SUBJ, WORKP2, "B1", ["arbeit_meeting", "arbeit_team"], "neutral"),
 ("nom.teilnehmen.b1", "nom", "An der Schulung {v} ___ teil.", ("nimmt", "nehmen"), SUBJ, WORKP2, "B1", ["bildung", "arbeit_team"], "neutral"),
 ("nom.dolmetschen.b1", "nom", "Bei der Verhandlung {v} ___ für uns.", ("dolmetscht", "dolmetschen"), SUBJ, "Berater Beraterin Experte Expertin Referent Referentin Assistent Assistentin", "B1", ["arbeit_kunden", "arbeit_meeting"], "neutral"),
 ("nom.einziehen.b1", "nom", "Im dritten Stock {v} ___ ein.", ("zieht", "ziehen"), SUBJ, WORKP2, "B1", ["wohnen", "arbeit_buero"], "neutral"),
 ("nom.verlassen.b1", "nom", "Zum Jahresende {v} ___ die Firma.", ("verlässt", "verlassen"), SUBJ, WORKP2, "B1", ["arbeit_team", "arbeit_bewerbung"], "neutral"),
 ("nom.einarbeiten.b1", "nom", "In dieser Woche {v} sich ___ ein.", ("arbeitet", "arbeiten"), SUBJ, "Praktikant Praktikantin Mitarbeiter Mitarbeiterin Kollege Kollegin Student Studentin", "B1", ["arbeit_team", "arbeit_bewerbung"], "neutral"),

 ("gen.attr.pflicht", "gen", "Die Pflicht ___ ist im Vertrag festgelegt.", None, GENATTR_, WORKP2, "C1", ["arbeit_recht", "arbeit_team"], "formal"),
 ("gen.attr.unterschrift", "gen", "Die Unterschrift ___ fehlt noch auf dem Antrag.", None, GENATTR_, WORKP2, "C1", ["arbeit_recht", "arbeit_team"], "formal"),
 ("gen.attr.befugnis", "gen", "Die Befugnis ___ ist klar begrenzt.", None, GENATTR_, WORKP2, "C1", ["arbeit_recht", "arbeit_team"], "formal"),
 ("gen.attr.auftrag", "gen", "Der Auftrag ___ wurde schriftlich bestätigt.", None, GENATTR_, WORKP2, "C1", ["arbeit_recht", "arbeit_team"], "formal"),
 ("gen.attr.anspruch", "gen", "Der Anspruch ___ besteht weiterhin.", None, GENATTR_, WORKP2, "C1", ["arbeit_recht", "arbeit_team"], "formal"),
 ("gen.attr.vertretung", "gen", "Die Vertretung ___ regelt die Geschäftsführung.", None, GENATTR_, WORKP2, "C1", ["arbeit_recht", "arbeit_team"], "formal"),
 ("gen.attr.beschwerde", "gen", "Die Beschwerde ___ wird derzeit geprüft.", None, GENATTR_, WORKP2, "C1", ["arbeit_recht", "arbeit_team"], "formal"),
 ("gen.attr.entlassung", "gen", "Die Entlassung ___ sorgte für Aufsehen.", None, GENATTR_, WORKP2, "C1", ["arbeit_recht", "arbeit_team"], "formal"),

 ("gen.attr.einsatz", "gen", "Der Einsatz ___ wurde im Bericht gewürdigt.", None, GENATTR_, WORKP2, "C1", ["arbeit_feedback", "arbeit_team"], "formal"),
 ("gen.attr.verdienst", "gen", "Das Verdienst ___ bleibt unbestritten.", None, GENATTR_, WORKP2, "C1", ["arbeit_feedback", "gesellschaft"], "formal"),
 ("gen.attr.zustimmung", "gen", "Die Zustimmung ___ ist Voraussetzung für den Beschluss.", None, GENATTR_, WORKP2, "C1", ["arbeit_recht", "arbeit_team"], "formal"),
 ("gen.attr.haftung", "gen", "Die Haftung ___ endet mit der Übergabe.", None, GENATTR_, WORKP2, "C1", ["arbeit_recht", "arbeit_kunden"], "formal"),
 ("gen.attr.zuverlaessigkeit", "gen", "Die Zuverlässigkeit ___ wird im Gutachten bestätigt.", None, GENATTR_, WORKP2, "C1", ["arbeit_recht", "arbeit_team"], "formal"),
 ("nom.warten.b1", "nom", "Im Wartezimmer {v} ___ schon seit einer Stunde.", ("wartet", "warten"), SUBJ, WORKP2, "B1", ["gesundheit", "arbeit_kunden"], "neutral"),
 ("nom.protestieren.b1", "nom", "Vor dem Rathaus {v} ___ gegen die Pläne.", ("protestiert", "protestieren"), SUBJ, WORKP2 + " Nachbar Nachbarin", "B1", ["gesellschaft", "stadt"], "neutral"),
 ("nom.bewerben.b1", "nom", "Für die Stelle {v} sich ___ seit Montag.", ("bewirbt", "bewerben"), SUBJ, "Bewerber Bewerberin Kandidat Kandidatin Student Studentin Praktikant Praktikantin", "B1", ["arbeit_bewerbung"], "neutral"),
 ("nom.verhandeln.b1", "nom", "Mit dem Lieferanten {v} ___ über den Preis.", ("verhandelt", "verhandeln"), SUBJ, WORKP2, "B1", ["arbeit_kunden", "handel"], "neutral"),
 ("nom.vertreten.b1", "nom", "Bei der Tagung {v} ___ unsere Firma.", ("vertritt", "vertreten"), SUBJ, WORKP2 + " Referent Referentin", "B1", ["arbeit_meeting", "arbeit_team"], "neutral"),
 ("nom.ankommen.b1", "nom", "Am Flughafen {v} ___ gerade an.", ("kommt", "kommen"), SUBJ, WORKP2 + " Gast", "B1", ["reisen", "mobilitaet"], "neutral"),
 ("nom.mitarbeiten.b1", "nom", "Im Projekt {v} ___ aktiv mit.", ("arbeitet", "arbeiten"), SUBJ, WORKP2, "B1", ["arbeit_projekt", "arbeit_team"], "neutral"),
]
STD3 = [
 ("akk.informieren.weak", "akk", "Per Mail informieren wir ___ über die Änderung.", None, TV("informieren", "akk"), WEAK_, "B1", ["arbeit_kunden", "arbeit_team"], "neutral"),
 ("akk.ueberzeugen.weak", "akk", "Mit Argumenten überzeugen wir ___ von unserem Plan.", None, TV("überzeugen", "akk"), WEAK_, "B1", ["arbeit_kunden", "arbeit_meeting"], "neutral"),
 ("akk.begleiten.weak", "akk", "Zum Termin begleiten wir ___ persönlich.", None, TV("begleiten", "akk"), WEAK_, "B1", ["arbeit_kunden", "arbeit_buero"], "neutral"),
 ("akk.einstellen.weak", "akk", "Zum Jahreswechsel stellen wir ___ fest ein.", None, TV("einstellen", "akk"), WEAK_, "B2", ["arbeit_bewerbung", "arbeit_team"], "neutral"),
 ("akk.beraten.weak", "akk", "Am Telefon beraten wir ___ kostenlos.", None, CX("beraten", "akk", "Bei „beraten“ steht das Objekt im Akkusativ."), WEAK_, "B1", ["arbeit_kunden", "gesundheit"], "neutral"),
 ("gen.attr.wunsch", "gen", "Die Bitte ___ wurde schnell erfüllt.", None, GENATTR_, WEAK_, "B2", ["arbeit_team", "arbeit_kunden"], "neutral"),
 ("gen.attr.ankunft", "gen", "Die Ankunft ___ verzögert sich.", None, GENATTR_, WEAK_, "B2", ["arbeit_kunden", "reisen"], "neutral"),
 ("gen.attr.besuch", "gen", "Der Besuch ___ war sehr angenehm.", None, GENATTR_, WEAK_, "B2", ["arbeit_kunden", "familie"], "neutral"),
 ("gen.attr.fehler", "gen", "Der Fehler ___ ist leicht zu beheben.", None, GENATTR_, WEAK_, "B2", ["arbeit_it", "arbeit_team"], "neutral"),
 ("dat.danken.person.b1", "dat", "Nach dem Projekt danken wir ___ persönlich.", None, TV("danken", "dat"), WORKP2, "B1", ["arbeit_projekt", "arbeit_team"], "neutral"),
 ("dat.schenken.person.b1", "dat", "Zum Jubiläum schenken wir ___ einen Gutschein.", None, TV("schenken", "dat"), WORKP2, "B1", ["arbeit_team", "arbeit_feedback"], "neutral"),
 ("dat.zeigen.person.b1", "dat", "Beim Rundgang zeigen wir ___ die neuen Räume.", None, TV("zeigen", "dat"), WORKP2, "B1", ["arbeit_buero", "arbeit_bewerbung"], "neutral"),
 ("gen.attr.leitung", "gen", "Die Leitung ___ übernimmt ab Montag Frau Weber.", None, GENATTR_, WORKP2, "B2", ["arbeit_team", "arbeit_projekt"], "neutral"),
 ("gen.attr.zukunft", "gen", "Die Zukunft ___ hängt von diesem Projekt ab.", None, GENATTR_, WORKP2, "B2", ["arbeit_projekt", "arbeit_team"], "neutral"),
 ("akk.fragen.weak", "akk", "Nach dem Weg fragen wir ___ .", None, TV("fragen", "akk"), WEAK_LIFE, "A2", ["stadt", "reisen", "alltag"], "neutral"),
 ("dat.danken.weak", "dat", "Nach dem Unfall danken wir ___ für die Hilfe.", None, TV("danken", "dat"), WEAK_LIFE, "A2", ["stadt", "alltag"], "neutral"),
 ("akk.treffen.weak", "akk", "Im Urlaub haben wir ___ zufällig wieder getroffen.", None, TV("treffen", "akk"), WEAK_LIFE, "A2", ["reisen", "freunde"], "neutral"),
 ("dat.glauben.weak", "dat", "Vor Gericht glauben alle ___ sofort.", None, TV("glauben", "dat"), "Zeuge Polizist Nachbar Herr Junge Tourist Pilot Jurist Experte Psychologe Journalist Fotograf", "B1", ["behoerde", "gesellschaft"], "neutral"),
 ("gen.attr.aussage", "gen", "Die Aussage ___ war sehr klar.", None, GENATTR_, "Zeuge Polizist Nachbar Herr Junge Tourist Pilot Jurist Experte Psychologe Journalist Fotograf Architekt Biologe", "B2", ["behoerde", "gesellschaft"], "neutral"),
 ("akk.kontaktieren.weak", "akk", "Am Montag kontaktieren wir ___ direkt.", None, CX("kontaktieren", "akk", "Bei „kontaktieren“ steht das Objekt im Akkusativ."), WEAK_, "B1", ["arbeit_kunden", "arbeit_bewerbung"], "neutral"),
 ("akk.unterstuetzen.weak", "akk", "Im Alltag unterstützen wir ___ gern.", None, CX("unterstützen", "akk", "Bei „unterstützen“ steht das Objekt im Akkusativ."), WEAK_, "B1", ["arbeit_team", "alltag"], "neutral"),
 ("dat.gratulieren.weak", "dat", "Zum Jubiläum gratulieren wir ___ herzlich.", None, TV("gratulieren", "dat"), WEAK_, "B1", ["arbeit_team", "familie"], "neutral"),
 ("dat.zuhoeren.weak", "dat", "Im Seminar hören wir ___ aufmerksam zu.", None, TV("zuhören", "dat"), WEAK_, "B1", ["bildung", "arbeit_meeting"], "neutral"),
 ("akk.besprechen.irregulaer", "akk", "Im Meeting besprechen wir ___ .", None, TV("besprechen", "akk", OBJA("besprechen")), "Thema Museum Firma Praxis Zentrum Ergebnis Konto Datum Praktikum Material", "A2", ["arbeit_meeting", "arbeit_projekt"], "neutral"),
 ("akk.suchen.irregulaer", "akk", "Im Internet suchen wir ___ .", None, TV("suchen", "akk"), "Thema Museum Firma Praxis Zentrum Konto Praktikum Café", "A2", ["arbeit_bewerbung", "reisen", "alltag"], "neutral"),
 ("akk.vergleichen.irregulaer", "akk", "Vor der Entscheidung vergleichen wir ___ .", None, TV("vergleichen", "akk"), "Thema Museum Firma Praxis Zentrum Konto Praktikum Studium", "A2", ["arbeit_bewerbung", "bildung", "geld"], "neutral"),
 ("akk.empfehlen.irregulaer", "akk", "Die Beraterin empfiehlt uns ___ .", None, TV("empfehlen", "akk"), "Thema Museum Firma Praxis Zentrum Konto Praktikum Studium", "A2", ["arbeit_bewerbung", "geld", "bildung"], "neutral"),

 ("nom.arbeiten.firma", "nom", "Seit Mai {v} ___ bei uns.", ("arbeitet", "arbeiten"), SUBJ, WORKP2, "B1", ["arbeit_team", "arbeit_bewerbung"], "neutral"),
 ("nom.sprechen.konferenz", "nom", "Auf der Konferenz {v} ___ zum Thema Klima.", ("spricht", "sprechen"), SUBJ, WORKP2 + " Experte Expertin", "B1", ["arbeit_meeting", "bildung", "umwelt"], "neutral"),
 ("nom.leiten.workshop", "nom", "Den Workshop {v} ___ .", ("leitet", "leiten"), SUBJ, WORKP2 + " Referent Referentin", "B1", ["arbeit_meeting", "bildung"], "neutral"),
 ("nom.beitragen.projekt", "nom", "Zum Erfolg des Projekts {v} ___ viel bei.", ("trägt", "tragen"), SUBJ, WORKP2, "B1", ["arbeit_projekt", "arbeit_feedback"], "neutral"),
 ("nom.melden.sich.kunde", "nom", "Am Montag {v} sich ___ bei uns.", ("meldet", "melden"), SUBJ, WORKP2 + " Bewerber Bewerberin", "B1", ["arbeit_kunden", "arbeit_bewerbung"], "neutral"),
 ("nom.fehlen.protokoll", "nom", "In der Akte {v} ___ .", ("fehlt", "fehlen"), TV("fehlen", "nom", "Das Subjekt steht im Nominativ."), "Unterschrift Seite Datum Protokoll Formular Dokument Foto Bericht Rechnung Vertrag Nachweis Zahl", "B1", ["arbeit_recht", "behoerde", "arbeit_buero"], "neutral"),
]
def std3():
    for base, case, text, vp, trig, pool_s, cefr, doms, reg in STD3 + STD3C:
        pool_all = inject([x for x in pool_s.split() if x in NOUNS])
        sg_pool = [i for i in pool_all if sg_ok(NOUNS[i])]; pl_pool = [i for i in pool_all if plural_ok(NOUNS[i])]
        if vp is None:
            emit(base + ".sg.01", case, "sg", text, trig, cefr, doms, sg_pool, ["def", "indef", "neg", "poss", "dem"], [0, 1, 2], reg, None, True)
            emit(base + ".pl.01", case, "pl", text, trig, cefr, doms, pl_pool, ["def", "neg", "poss", "dem", "none"] if case != "gen" else ["def", "neg", "poss", "dem"], [0, 1, 2], reg, None, True)
            if case == "gen":
                emit(base + ".strong.pl.01", case, "pl", text, trig, cefr, doms, pl_pool, ["none"], [1, 2], "formal", None, True)
            continue
        emit(base + ".sg.01", case, "sg", text.replace("{v}", vp[0]), trig, cefr, doms, sg_pool, ["def", "indef", "neg", "poss", "dem"], [0, 1, 2], reg, None, True, verb=vp[0])
        emit(base + ".pl.01", case, "pl", text.replace("{v}", vp[1]), trig, cefr, doms, pl_pool, ["def", "neg", "poss", "dem", "none"], [0, 1, 2], reg, None, True, verb=vp[1])

derive(); mass(); std(); mass2(); mass3(); std3()
