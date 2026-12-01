"""Frame source (hand-written). Emitted to data/grammar/frames.yaml by build_frames.py."""
import seedlib as sl
F = []
SG_PL = {"sg": None, "pl": None}
DET_ALL = ["def", "indef", "poss", "neg", "dem", "none"]
DET_NOGEN = ["def", "indef", "poss", "neg", "dem"]
CASE_DE = sl.CASE_DE
def NPG(case, sem, number=("sg", "pl"), det=None, adj=(0, 1, 2), cmax=None):
    if det is None: det = DET_NOGEN if case == "gen" else DET_ALL
    g = dict(type="np", case=case, number=list(number), det=list(det), adj_count=list(adj), noun_sem=list(sem))
    if cmax: g["noun_cefr_max"] = cmax
    g["adj_sem_ok"] = True
    return g
def agree(sg, pl): return {"sg": sg, "pl": pl}
def T(kind, i, case, text=None):
    if text: return dict(kind=kind, id=i, text_de=text)
    return sl.trigger((kind, i, None), dict(case=case))
SUBJ = dict(kind="construction", id="subjekt", text_de="Das Subjekt steht im Nominativ.")
PRED = dict(kind="verb", id="sein", text_de="Nach „sein“ steht der Nominativ.")
def fr(id, text, gap, trig, cefr, doms, reg="neutral", slots=None, locked=True, direction=None):
    d = dict(id=id, text=text)
    if slots: d["slots"] = slots
    trig = name_the_decider(trig, text)
    d.update(gap=gap, trigger=trig, cefr=cefr, domains=list(doms), register=reg, case_locked=locked, direction=direction)
    F.append(d)

DAT_PREPS = {"mit", "von", "bei", "zu", "aus", "nach", "seit", "gegenüber", "außer"}
def name_the_decider(trig, text):
    """"Warum dieser Kasus?" names the word that decides the case in THIS sentence, never "der Präposition" / "diesem Verb"."""
    t = trig.get("text_de", "")
    if t.startswith("Nach der Präposition"):
        before = text.split("___")[0].split()
        prep = before[-1].lower() if before else ""
        if prep in DAT_PREPS:
            rest = t.split(". ", 1)[1] if ". " in t else ""
            return dict(trig, text_de=(f"„{prep}“ verlangt den Dativ. " + rest).strip())
    return trig

# ---------------- NOMINATIV (np) ----------------
fr("nom.beginnen.meeting.01", "Heute {v} ___ um zehn Uhr.", NPG("nom", ["event"]), SUBJ, "A1", ["arbeit_meeting", "arbeit_projekt"], slots={"v": agree("beginnt", "beginnen")})
fr("nom.erreichbar.team.01", "Leider {v} ___ heute nicht erreichbar.", NPG("nom", ["person", "role"]), SUBJ, "A2", ["arbeit_team", "arbeit_kunden"], slots={"v": agree("ist", "sind")})
fr("nom.stehen.buero.01", "Im Büro {v} ___ neben dem Fenster.", NPG("nom", ["device", "object"]), SUBJ, "A1", ["arbeit_buero"], slots={"v": agree("steht", "stehen")})
fr("nom.stehen.wohnen.01", "Im Wohnzimmer {v} ___ neben dem Sofa.", NPG("nom", ["object", "device"]), SUBJ, "A1", ["wohnen"], slots={"v": agree("steht", "stehen")})
fr("nom.bleiben.homeoffice.01", "Heute {v} ___ im Homeoffice.", NPG("nom", ["person", "role"]), T("verb", "bleiben", "nom", "Das Subjekt steht im Nominativ."), "A2", ["arbeit_homeoffice", "arbeit_team"], slots={"v": agree("bleibt", "bleiben")})
fr("nom.sein.rolle.01", "Er ist ___ in unserer Firma.", NPG("nom", ["role"], number=["sg"], det=["indef", "neg", "def", "poss"], adj=(0, 1)), PRED, "A1", ["arbeit_team", "arbeit_buero"])
fr("nom.sein.rolle.02", "Sie ist ___ an unserer Schule.", NPG("nom", ["role"], number=["sg"], det=["indef", "neg", "def", "poss"], adj=(0, 1)), PRED, "A1", ["bildung", "gesundheit"])
fr("nom.kommen.meeting.01", "Morgen {v} ___ zur Besprechung.", NPG("nom", ["person", "role"]), SUBJ, "A1", ["arbeit_meeting", "arbeit_kunden"], slots={"v": agree("kommt", "kommen")})
fr("nom.kommen.freizeit.01", "Am Wochenende {v} ___ zu Besuch.", NPG("nom", ["person"]), SUBJ, "A1", ["familie", "freizeit"], slots={"v": agree("kommt", "kommen")})
fr("nom.funktionieren.it.01", "Seit gestern {v} ___ nicht mehr.", NPG("nom", ["software", "device", "service"]), SUBJ, "A2", ["arbeit_it", "tech"], slots={"v": agree("funktioniert", "funktionieren")})
fr("nom.wichtig.recht.01", "Im Moment {v} ___ sehr wichtig.", NPG("nom", ["abstract", "process"]), SUBJ, "B1", ["arbeit_recht", "arbeit_nachhaltigkeit", "arbeit_projekt"], slots={"v": agree("ist", "sind")})
fr("nom.liegen.essen.01", "Im Kühlschrank {v} ___ .", NPG("nom", ["food"]), SUBJ, "A1", ["essen", "alltag"], slots={"v": agree("liegt", "liegen")})
fr("nom.schmecken.kantine.01", "In der Kantine {v} ___ heute besonders gut.", NPG("nom", ["food"]), SUBJ, "A2", ["essen", "arbeit_buero"], slots={"v": agree("schmeckt", "schmecken")})
fr("nom.warten.mobil.01", "An der Haltestelle {v} ___ auf den Bus.", NPG("nom", ["person", "role"]), SUBJ, "A1", ["mobilitaet", "reisen", "alltag"], slots={"v": agree("wartet", "warten")})
fr("nom.arbeiten.gesund.01", "Im Krankenhaus {v} ___ seit Jahren.", NPG("nom", ["role"]), SUBJ, "A2", ["gesundheit", "arbeit_team"], slots={"v": agree("arbeitet", "arbeiten")})
fr("nom.entstehen.stadt.01", "In der Stadt {v} ___ .", NPG("nom", ["place", "service", "organisation"]), SUBJ, "B1", ["stadt", "umwelt"], slots={"v": agree("entsteht", "entstehen")})
fr("nom.zeitung.medien.01", "Heute {v} ___ in der Zeitung.", NPG("nom", ["message", "document", "event"]), SUBJ, "B1", ["medien", "gesellschaft"], slots={"v": agree("steht", "stehen")})

# ---------------- AKKUSATIV (np) ----------------
fr("akk.brauchen.meeting.01", "Für die Besprechung brauchen wir ___ .", NPG("akk", ["device", "object", "document"]), T("verb", "brauchen", "akk"), "A1", ["arbeit_meeting", "arbeit_buero"])
fr("akk.suchen.projekt.01", "Wir suchen ___ für das Projekt.", NPG("akk", ["person", "role", "software", "document"]), T("verb", "suchen", "akk"), "A1", ["arbeit_projekt", "arbeit_team"])
fr("akk.bestellen.buero.01", "Die Firma bestellt ___ noch heute.", NPG("akk", ["device", "object", "software"]), T("verb", "bestellen", "akk"), "A1", ["arbeit_buero", "handel"])
fr("akk.besuchen.kunden.01", "Am Montag besuchen wir ___ in Hamburg.", NPG("akk", ["person", "role", "organisation"]), T("verb", "besuchen", "akk"), "A2", ["arbeit_kunden"])
fr("akk.einladen.team.01", "Wir laden ___ zur Feier ein.", NPG("akk", ["person", "role"]), T("verb", "einladen", "akk"), "A2", ["arbeit_team", "familie"])
fr("akk.lesen.freizeit.01", "Am Wochenende lese ich ___ .", NPG("akk", ["document", "message"]), T("verb", "lesen", "akk"), "A1", ["kultur", "freizeit"])
fr("akk.informieren.kunden.01", "Wir informieren ___ morgen.", NPG("akk", ["person", "role", "organisation"]), T("verb", "informieren", "akk"), "A2", ["arbeit_kunden", "arbeit_team"])
fr("akk.bearbeiten.projekt.01", "Das Team bearbeitet ___ bis Freitag.", NPG("akk", ["document", "process", "message"]), T("verb", "bearbeiten", "akk"), "B1", ["arbeit_projekt", "behoerde", "arbeit_recht"])
fr("akk.pruefen.it.01", "Zuerst prüfen wir ___ gründlich.", NPG("akk", ["document", "software", "device"]), T("verb", "prüfen", "akk"), "B1", ["arbeit_it", "arbeit_finanzen", "arbeit_recht"])
fr("akk.fuer.projekt.01", "Für ___ brauchen wir mehr Zeit.", NPG("akk", ["event", "process", "service"]), T("prep", "für", "akk"), "A2", ["arbeit_projekt", "arbeit_meeting"])
fr("akk.durch.reisen.01", "Auf der Reise fahren wir durch ___ .", NPG("akk", ["place", "nature"]), T("prep", "durch", "akk"), "A2", ["reisen", "natur"])
fr("akk.ohne.it.01", "Ohne ___ können wir nicht arbeiten.", NPG("akk", ["device", "software", "service", "person"]), T("prep", "ohne", "akk"), "A2", ["arbeit_it", "arbeit_homeoffice"])
fr("akk.gegen.gesellschaft.01", "Am Samstag demonstrieren wir gegen ___ .", NPG("akk", ["abstract", "process", "event"]), T("prep", "gegen", "akk"), "B1", ["gesellschaft", "umwelt"])
fr("akk.um.kuemmern.01", "Die Kollegin kümmert sich um ___ .", NPG("akk", ["process", "document", "service", "event", "person"]), T("prep", "um", "akk"), "B1", ["arbeit_projekt", "arbeit_kunden", "arbeit_finanzen"])
fr("akk.es_gibt.essen.01", "Zum Frühstück gibt es ___ .", NPG("akk", ["food"]), T("construction", "es_gibt", "akk", "Nach „es gibt“ steht der Akkusativ."), "A1", ["essen", "reisen", "alltag"])
fr("akk.kaufen.buero.01", "Heute kaufe ich ___ für das Büro.", NPG("akk", ["device", "object"]), T("verb", "kaufen", "akk"), "A1", ["arbeit_buero", "einkauf"])
fr("akk.sehen.foto.01", "Auf dem Foto sehe ich ___ .", NPG("akk", ["person", "object", "place", "nature", "vehicle"]), T("verb", "sehen", "akk"), "A1", ["freizeit", "reisen"])
fr("akk.nehmen.mobil.01", "Zur Arbeit nehme ich ___ .", NPG("akk", ["vehicle"]), T("verb", "nehmen", "akk"), "A1", ["mobilitaet", "reisen"])
fr("akk.unterschreiben.recht.01", "Bitte unterschreiben Sie ___ heute noch.", NPG("akk", ["document"]), T("verb", "unterschreiben", "akk"), "B1", ["arbeit_recht", "behoerde"], reg="formal")
fr("akk.erstellen.projekt.01", "Wir erstellen ___ gemeinsam.", NPG("akk", ["document", "process", "message"]), T("verb", "erstellen", "akk"), "B1", ["arbeit_projekt", "arbeit_meeting"])
fr("akk.bekommen.gesund.01", "Beim Arzt bekomme ich ___ .", NPG("akk", ["document", "service"]), T("construction", "bekommen", "akk", "Bei „bekommen“ steht das Objekt im Akkusativ."), "A2", ["gesundheit", "behoerde"])
fr("akk.vermeiden.nachhaltig.01", "Die Firma vermeidet ___ .", NPG("akk", ["abstract", "process"]), T("verb", "vermeiden", "akk"), "B1", ["arbeit_nachhaltigkeit", "umwelt"])
fr("akk.bauen.stadt.01", "Die Stadt baut ___ am Fluss.", NPG("akk", ["place", "service"]), T("construction", "bauen", "akk", "Bei „bauen“ steht das Objekt im Akkusativ."), "A2", ["stadt", "wohnen"])

# ---------------- DATIV (np) ----------------
fr("dat.helfen.team.01", "Ich helfe ___ bei der Arbeit.", NPG("dat", ["person", "role"]), T("verb", "helfen", "dat"), "A1", ["arbeit_team", "familie"])
fr("dat.danken.team.01", "Die Chefin dankt ___ für die gute Arbeit.", NPG("dat", ["person", "role"]), T("verb", "danken", "dat"), "A2", ["arbeit_team", "arbeit_projekt"])
fr("dat.schicken.kunden.01", "Wir schicken ___ heute das Angebot.", NPG("dat", ["person", "role", "organisation"]), T("verb", "schicken", "dat"), "A2", ["arbeit_kunden", "handel"])
fr("dat.zeigen.it.01", "Die Beraterin zeigt ___ das neue System.", NPG("dat", ["person", "role"]), T("verb", "zeigen", "dat"), "A2", ["arbeit_it", "arbeit_team"])
fr("dat.erklaeren.gesund.01", "Die Ärztin erklärt ___ alles genau.", NPG("dat", ["person", "role"]), T("verb", "erklären", "dat"), "A2", ["gesundheit", "arbeit_team"])
fr("dat.gehoeren.alltag.01", "Das Handy gehört ___ .", NPG("dat", ["person", "role", "organisation"]), T("verb", "gehören", "dat"), "A2", ["alltag", "arbeit_buero"])
fr("dat.gefallen.meeting.01", "Der Vorschlag gefällt ___ sehr gut.", NPG("dat", ["person", "role"]), T("verb", "gefallen", "dat"), "B1", ["arbeit_meeting", "arbeit_feedback", "arbeit_team"])
fr("dat.gratulieren.team.01", "Wir gratulieren ___ zum Erfolg.", NPG("dat", ["person", "role", "organisation"]), T("verb", "gratulieren", "dat"), "B1", ["arbeit_team", "familie"])
fr("dat.antworten.kunden.01", "Er antwortet ___ sofort per E-Mail.", NPG("dat", ["person", "role", "organisation"]), T("verb", "antworten", "dat"), "B1", ["arbeit_kunden", "arbeit_homeoffice"])
fr("dat.mit.team.01", "Mit ___ arbeite ich gern zusammen.", NPG("dat", ["person", "role", "organisation"]), T("prep", "mit", "dat"), "A2", ["arbeit_team", "arbeit_projekt"])
fr("dat.nach.event.01", "Nach ___ gehen wir zusammen essen.", NPG("dat", ["event"]), T("prep", "nach", "dat"), "A2", ["arbeit_meeting", "freizeit"])
fr("dat.bei.it.01", "Bei ___ hilft uns die IT.", NPG("dat", ["abstract", "event", "process"]), T("prep", "bei", "dat"), "B1", ["arbeit_it", "tech"])
fr("dat.von.kunden.01", "Die E-Mail kommt von ___ .", NPG("dat", ["person", "role", "organisation"]), T("prep", "von", "dat"), "A2", ["arbeit_kunden", "behoerde"])
fr("dat.mit.fahrzeug.01", "Wir fahren mit ___ zur Arbeit.", NPG("dat", ["vehicle"]), T("prep", "mit", "dat"), "A1", ["mobilitaet", "arbeit_buero"])
fr("dat.zu.person.01", "Heute gehen wir zu ___ .", NPG("dat", ["person", "role", "event"]), T("prep", "zu", "dat"), "A1", ["gesundheit", "arbeit_meeting"])
fr("dat.aus.ort.01", "Der Kollege kommt gerade aus ___ .", NPG("dat", ["place", "event"]), T("prep", "aus", "dat"), "A2", ["arbeit_buero", "reisen"])
fr("dat.seit.zeit.01", "Seit ___ arbeite ich im Homeoffice.", NPG("dat", ["time", "event"]), T("prep", "seit", "dat"), "A2", ["arbeit_homeoffice", "wohnen", "alltag", "arbeit_projekt"])
fr("dat.wo.auf.buero.01", "Wo liegt der Bericht? Er liegt auf ___ .", NPG("dat", ["object", "device"]), T("prep", "auf", "dat"), "A2", ["arbeit_buero", "wohnen"], locked=False, direction="wo")
fr("akk.wohin.auf.buero.01", "Wohin legst du den Bericht? Ich lege ihn auf ___ .", NPG("akk", ["object", "device"]), T("prep", "auf", "akk"), "A2", ["arbeit_buero", "wohnen"], locked=False, direction="wohin")
fr("dat.wo.in.arbeit.01", "Wo arbeitet Jonas heute? Er arbeitet in ___ .", NPG("dat", ["place"]), T("prep", "in", "dat"), "A2", ["arbeit_homeoffice", "arbeit_buero", "stadt"], locked=False, direction="wo")
fr("akk.wohin.in.arbeit.01", "Wohin geht Jonas heute? Er geht in ___ .", NPG("akk", ["place"]), T("prep", "in", "akk"), "A2", ["arbeit_buero", "stadt", "gesundheit"], locked=False, direction="wohin")
fr("dat.wo.vor.parken.01", "Wo parkt dein Vater das Auto? Er parkt es vor ___ .", NPG("dat", ["place"]), T("prep", "vor", "dat"), "A2", ["mobilitaet", "wohnen"], locked=False, direction="wo")
fr("akk.wohin.vor.parken.01", "Wohin fährt dein Vater das Auto? Er fährt es vor ___ .", NPG("akk", ["place"]), T("prep", "vor", "akk"), "A2", ["mobilitaet", "wohnen"], locked=False, direction="wohin")
fr("dat.wo.neben.buero.01", "Wo steht der Drucker? Er steht neben ___ .", NPG("dat", ["object", "device", "place"]), T("prep", "neben", "dat"), "A2", ["arbeit_buero", "wohnen"], locked=False, direction="wo")
fr("akk.wohin.neben.buero.01", "Wohin stellst du den Drucker? Ich stelle ihn neben ___ .", NPG("akk", ["object", "device", "place"]), T("prep", "neben", "akk"), "A2", ["arbeit_buero", "wohnen"], locked=False, direction="wohin")
fr("dat.wo.an.wand.01", "Wo stehen wir? Wir stehen an ___ .", NPG("dat", ["object", "place", "device"]), T("prep", "an", "dat"), "A2", ["wohnen", "kultur"], locked=False, direction="wo")
fr("akk.wohin.an.wand.01", "Wohin stellen wir uns? Wir stellen uns an ___ .", NPG("akk", ["object", "place", "device"]), T("prep", "an", "akk"), "A2", ["wohnen", "kultur"], locked=False, direction="wohin")
fr("dat.wo.hinter.stuhl.01", "Wo steht der Stuhl? Er steht hinter ___ .", NPG("dat", ['object', 'place', 'device']), T("prep", "hinter", "dat"), "A2", ['wohnen', 'arbeit_buero'], locked=False, direction="wo")
fr("akk.wohin.hinter.stuhl.01", "Wohin stellst du den Stuhl? Ich stelle ihn hinter ___ .", NPG("akk", ['object', 'place', 'device']), T("prep", "hinter", "akk"), "A2", ['wohnen', 'arbeit_buero'], locked=False, direction="wohin")
fr("dat.wo.zwischen.moebel.01", "Wo steht der Tisch? Er steht zwischen ___ .", NPG("dat", ['object', 'device'], number=("pl",)), T("prep", "zwischen", "dat"), "A2", ['wohnen', 'arbeit_buero'], locked=False, direction="wo")
fr("akk.wohin.zwischen.moebel.01", "Wohin stellst du den Tisch? Ich stelle ihn zwischen ___ .", NPG("akk", ['object', 'device'], number=("pl",)), T("prep", "zwischen", "akk"), "A2", ['wohnen', 'arbeit_buero'], locked=False, direction="wohin")
fr("dat.wo.in.behaelter.01", "Wo liegt der Schlüssel? Er liegt in ___ .", NPG("dat", ['object', 'place']), T("prep", "in", "dat"), "A2", ['alltag', 'wohnen'], locked=False, direction="wo")
fr("akk.wohin.in.behaelter.01", "Wohin legst du den Schlüssel? Ich lege ihn in ___ .", NPG("akk", ['object', 'place']), T("prep", "in", "akk"), "A2", ['alltag', 'wohnen'], locked=False, direction="wohin")
fr("dat.wo.auf.platz.01", "Wo steht das Auto? Es steht auf ___ .", NPG("dat", ['place']), T("prep", "auf", "dat"), "A2", ['mobilitaet', 'stadt'], locked=False, direction="wo")
fr("akk.wohin.auf.platz.01", "Wohin fährst du das Auto? Ich fahre es auf ___ .", NPG("akk", ['place']), T("prep", "auf", "akk"), "A2", ['mobilitaet', 'stadt'], locked=False, direction="wohin")
fr("dat.wo.an.ufer.01", "Wo wartet Jonas? Er wartet an ___ .", NPG("dat", ['place', 'object']), T("prep", "an", "dat"), "A2", ['stadt', 'reisen'], locked=False, direction="wo")
fr("akk.wohin.an.ufer.01", "Wohin geht Jonas? Er geht an ___ .", NPG("akk", ['place', 'object']), T("prep", "an", "akk"), "A2", ['stadt', 'reisen'], locked=False, direction="wohin")
fr("dat.wo.vor.tuer.01", "Wo wartet der Kunde? Er wartet vor ___ .", NPG("dat", ['place', 'object']), T("prep", "vor", "dat"), "A2", ['arbeit_buero', 'stadt'], locked=False, direction="wo")
fr("akk.wohin.vor.tuer.01", "Wohin geht der Kunde? Er geht vor ___ .", NPG("akk", ['place', 'object']), T("prep", "vor", "akk"), "A2", ['arbeit_buero', 'stadt'], locked=False, direction="wohin")
fr("dat.wo.neben.person.01", "Wo sitzt Anna? Sie sitzt neben ___ .", NPG("dat", ['person']), T("prep", "neben", "dat"), "A2", ['arbeit_meeting', 'alltag'], locked=False, direction="wo")
fr("akk.wohin.neben.person.01", "Wohin setzt sich Anna? Sie setzt sich neben ___ .", NPG("akk", ['person']), T("prep", "neben", "akk"), "A2", ['arbeit_meeting', 'alltag'], locked=False, direction="wohin")
fr("dat.wo.ueber.lampe.01", "Wo hängt die Lampe? Sie hängt über ___ .", NPG("dat", ['object', 'device']), T("prep", "über", "dat"), "B1", ['wohnen'], locked=False, direction="wo")
fr("akk.wohin.ueber.lampe.01", "Wohin hängst du die Lampe? Ich hänge sie über ___ .", NPG("akk", ['object', 'device']), T("prep", "über", "akk"), "B1", ['wohnen'], locked=False, direction="wohin")
fr("dat.wo.unter.ordner.01", "Wo liegt der Ordner? Er liegt unter ___ .", NPG("dat", ['object', 'device']), T("prep", "unter", "dat"), "B1", ['wohnen', 'arbeit_buero'], locked=False, direction="wo")
fr("akk.wohin.unter.ordner.01", "Wohin legst du den Ordner? Ich lege ihn unter ___ .", NPG("akk", ['object', 'device']), T("prep", "unter", "akk"), "B1", ['wohnen', 'arbeit_buero'], locked=False, direction="wohin")
fr("dat.ab.zeit.01", "Ab ___ gilt die neue Regel.", NPG("dat", ["time"], number=("sg",), det=["def","dem"]), T("prep", "ab", "dat"), "A2", ["arbeit_buero","alltag"])
fr("dat.ausser.person.01", "Alle sind pünktlich, außer ___ .", NPG("dat", ["person"]), T("prep", "außer", "dat"), "A2", ["arbeit_meeting","alltag"])
fr("dat.gegenueber.ort.01", "Das Café liegt gegenüber ___ .", NPG("dat", ["place"], number=("sg",)), T("prep", "gegenüber", "dat"), "B1", ["stadt","alltag"])

def NPN(case, sem, adj=(1, 2)): return dict(type="np", case=case, number=["sg", "pl"], det=["none"], adj_count=list(adj), noun_sem=list(sem), adj_sem_ok=True)
fr("dat.mit.zutat.strong.01", "Mit ___ schmeckt das Frühstück besser.", NPN("dat", ["food"]), T("prep", "mit", "dat"), "B1", ["essen", "reisen"])
fr("dat.bei.wetter.strong.01", "Bei ___ bleibe ich zu Hause.", NPN("dat", ["nature"]), T("prep", "bei", "dat"), "B1", ["gesundheit", "natur"])
fr("dat.mit.arbeit.strong.01", "Mit ___ arbeitet es sich besser.", NPN("dat", ["abstract"]), T("prep", "mit", "dat"), "B1", ["arbeit_team", "arbeit_projekt"])

# ---------------- GENITIV (np) ----------------
fr("gen.wegen.buero.01", "Wegen ___ ist das Büro geschlossen.", NPG("gen", ["event", "process"]), T("prep", "wegen", "gen"), "B1", ["arbeit_buero", "arbeit_team", "arbeit_projekt", "stadt"])
fr("gen.trotz.projekt.01", "Trotz ___ bleiben wir im Plan.", NPG("gen", ["abstract", "event", "process"]), T("prep", "trotz", "gen"), "B1", ["arbeit_projekt", "arbeit_meeting"])
fr("gen.waehrend.meeting.01", "Während ___ bleibt das Handy aus.", NPG("gen", ["event"]), T("prep", "während", "gen"), "B1", ["arbeit_meeting", "kultur"])
fr("gen.statt.mobil.01", "Statt ___ nehmen wir den Bus.", NPG("gen", ["vehicle"]), T("prep", "statt", "gen"), "B1", ["mobilitaet", "stadt"])
fr("gen.aufgrund.stadt.01", "Aufgrund ___ bleibt die Straße gesperrt.", NPG("gen", ["event", "abstract", "process"]), T("prep", "aufgrund", "gen"), "B2", ["stadt", "umwelt"], reg="formal")
fr("gen.innerhalb.kunden.01", "Innerhalb ___ bekommen Sie eine Antwort.", NPG("gen", ["time"]), T("prep", "innerhalb", "gen"), "B2", ["arbeit_kunden", "behoerde", "arbeit_projekt", "arbeit_recht", "alltag", "gesundheit"], reg="formal")
fr("gen.ausserhalb.homeoffice.01", "Außerhalb ___ antwortet niemand.", NPG("gen", ["time"]), T("prep", "außerhalb", "gen"), "B2", ["arbeit_homeoffice", "arbeit_kunden", "arbeit_meeting", "arbeit_team"], reg="formal")
fr("gen.angesichts.finanzen.01", "Angesichts ___ steigen die Preise weiter.", NPG("gen", ["abstract", "process"]), T("prep", "angesichts", "gen"), "C1", ["arbeit_finanzen", "geld", "einkauf"], reg="formal")
fr("gen.zugunsten.nachhaltig.01", "Zugunsten ___ verzichtet die Firma auf Gewinn.", NPG("gen", ["abstract"]), T("prep", "zugunsten", "gen"), "C1", ["arbeit_nachhaltigkeit", "umwelt"], reg="formal")
fr("gen.hinsichtlich.recht.01", "Hinsichtlich ___ gibt es noch offene Fragen.", NPG("gen", ["abstract", "document"]), T("prep", "hinsichtlich", "gen"), "C1", ["arbeit_recht", "arbeit_projekt"], reg="formal")
GENATTR = lambda: dict(kind="construction", id="genitivattribut", text_de="Die Lücke gehört zum Nomen davor und sagt, wessen es ist (von wem oder wovon). Ein Nomen, das so zu einem anderen Nomen gehört, steht im Genitiv.")
fr("gen.attr.farbe.01", "Der Anstrich ___ gefällt mir nicht.", NPG("gen", ["object", "vehicle", "device", "place"]), GENATTR(), "B1", ["alltag", "mobilitaet", "wohnen"])
fr("gen.attr.mitglieder.01", "Die Mitglieder ___ treffen sich am Montag.", NPG("gen", ["organisation"]), GENATTR(), "B1", ["arbeit_team", "gesellschaft"])
fr("gen.attr.termin.01", "Der Termin ___ ist am Dienstag.", NPG("gen", ["person", "role"]), GENATTR(), "B1", ["arbeit_kunden", "arbeit_meeting", "arbeit_team"])
fr("gen.attr.adresse.01", "Die Adresse ___ steht im Vertrag.", NPG("gen", ["person", "role", "organisation"]), GENATTR(), "B2", ["arbeit_recht", "arbeit_kunden"])
fr("gen.attr.passwort.01", "Das Passwort ___ ist abgelaufen.", NPG("gen", ["person", "role"]), GENATTR(), "B1", ["arbeit_it", "tech", "arbeit_team", "arbeit_kunden"])
fr("gen.attr.schutz.01", "Der Schutz ___ ist uns wichtig.", NPG("gen", ["nature", "document"]), GENATTR(), "B1", ["umwelt", "arbeit_recht"])
fr("gen.attr.groesse.01", "Die Abmessung ___ ist ideal für uns.", NPG("gen", ["place", "device", "object"]), GENATTR(), "B1", ["wohnen", "arbeit_buero"])
fr("gen.attr.akku.01", "Der Akku ___ hält nur zwei Stunden.", NPG("gen", ["device"]), GENATTR(), "B1", ["tech", "alltag"])


fr("gen.wegen.strong.01", "Wegen ___ bleibt das Büro heute geschlossen.", NPN("gen", ["event", "process", "abstract"]), T("prep", "wegen", "gen"), "B2", ["arbeit_buero", "arbeit_team", "stadt", "reisen", "natur"], reg="formal")
fr("gen.trotz.strong.01", "Trotz ___ erreicht das Team sein Ziel.", NPN("gen", ["abstract", "event", "process"]), T("prep", "trotz", "gen"), "B2", ["arbeit_projekt", "arbeit_finanzen", "umwelt", "natur"], reg="formal")
fr("gen.aufgrund.strong.01", "Aufgrund ___ bleibt die Brücke gesperrt.", NPN("gen", ["event", "abstract", "process", "nature"]), T("prep", "aufgrund", "gen"), "C1", ["stadt", "umwelt", "natur", "arbeit_recht"], reg="formal")
fr("gen.waehrend.strong.01", "Während ___ bleibt das Handy aus.", NPN("gen", ["event", "time"]), T("prep", "während", "gen"), "B2", ["arbeit_meeting", "kultur", "natur", "reisen"], reg="formal")

# ---------------- Personalpronomen ----------------
ALL9 = ["1sg", "2sg", "3sg_m", "3sg_f", "3sg_n", "1pl", "2pl", "3pl", "formal"]
P8 = ["1sg", "2sg", "3sg_m", "3sg_f", "1pl", "2pl", "3pl", "formal"]
P7 = ["1sg", "2sg", "3sg_m", "3sg_f", "1pl", "2pl", "3pl"]
def PRE(**kw):
    d = {"1sg": "", "2sg": ["Hallo Lena!", "Hallo Tim!", "Hallo Mia!"], "3sg_m": ["Jonas ist neu im Team.", "Tim ist neu im Team.", "Paul ist neu im Team."],
         "3sg_f": ["Lena ist neu im Team.", "Mia ist neu im Team.", "Anna ist neu im Team."], "3sg_n": "Das Team ist neu.",
         "1pl": "", "2pl": ["Hallo zusammen!", "Hallo ihr beiden!"], "3pl": ["Die Kunden warten.", "Die Gäste warten.", "Die Kollegen warten."],
         "formal": ["Guten Tag, Frau Weber.", "Guten Tag, Herr Weber.", "Guten Tag, Frau Schmidt."]}
    d.update(kw); return d
PRE_THING = PRE(**{"3sg_n": "Das Projekt ist neu."})
PRE_PRIV = PRE(**{"3sg_m": "Das ist Jonas.", "3sg_f": "Das ist Lena.", "3sg_n": "Das Kind ist draußen.", "3pl": "Die Kinder spielen im Garten."})
PRE_FAM = PRE(**{"3sg_m": "Mein Bruder wohnt in Köln.", "3sg_f": "Meine Cousine wohnt in Köln.", "3pl": "Meine Eltern wohnen in Köln."})
PRE_MED = PRE(**{"3sg_m": "Jonas hat Rückenschmerzen.", "3sg_f": "Lena hat Rückenschmerzen.", "3sg_n": "Das Kind ist krank.", "3pl": "Die Patienten warten."})
PRE_FOOD = PRE(**{"3sg_m": "Das ist Jonas.", "3sg_f": "Das ist Lena.", "3sg_n": "Das Kind hat Hunger.", "3pl": "Die Kinder haben Hunger."})
def PG(case, persons): return dict(type="pron", pron_type="personal", case=case, person=list(persons))
SUBJ_P = dict(kind="construction", id="subjekt", text_de="Das Subjekt steht im Nominativ.")
# nominativ: slots pre + v keyed by person
def conj(stem_forms): return dict(zip(ALL9, stem_forms))
fr("pron.nom.homeoffice.01", "{pre} Heute {v} ___ im Homeoffice.", PG("nom", ALL9), SUBJ_P, "A2", ["arbeit_homeoffice"],
   slots={"pre": PRE(**{"3sg_n": "Das Team ist klein."}), "v": conj(["arbeite", "arbeitest", "arbeitet", "arbeitet", "arbeitet", "arbeiten", "arbeitet", "arbeiten", "arbeiten"])})
fr("pron.nom.meeting.01", "{pre} Morgen {v} ___ zur Besprechung.", PG("nom", ALL9), SUBJ_P, "A1", ["arbeit_meeting"],
   slots={"pre": PRE(**{"3sg_n": "Das Team ist komplett."}), "v": conj(["komme", "kommst", "kommt", "kommt", "kommt", "kommen", "kommt", "kommen", "kommen"])})
fr("pron.nom.reise.01", "{pre} Am Wochenende {v} ___ nach Berlin.", PG("nom", ALL9), SUBJ_P, "A1", ["reisen"],
   slots={"pre": PRE(**{"3sg_n": "Das Kind ist gesund."}), "v": conj(["fahre", "fährst", "fährt", "fährt", "fährt", "fahren", "fahrt", "fahren", "fahren"])})
# akkusativ
fr("pron.akk.kennen.team.01", "{pre} Das Team kennt ___ noch nicht.", PG("akk", ALL9), T("verb", "kennen", "akk"), "A1", ["arbeit_team"], slots={"pre": PRE_THING})
fr("pron.akk.anrufen.kunden.01", "{pre} Die Chefin ruft ___ morgen an.", PG("akk", ALL9), T("verb", "anrufen", "akk"), "A2", ["arbeit_kunden", "arbeit_team"], slots={"pre": PRE()})
fr("pron.akk.brauchen.it.01", "{pre} Die Abteilung braucht ___ dringend.", PG("akk", ALL9), T("verb", "brauchen", "akk"), "A2", ["arbeit_it", "arbeit_projekt"], slots={"pre": PRE_THING})
fr("pron.akk.besuchen.familie.01", "{pre} Meine Schwester besucht ___ am Wochenende.", PG("akk", P7), T("verb", "besuchen", "akk"), "A2", ["familie", "alltag"], slots={"pre": PRE_FAM})
fr("pron.akk.finden.projekt.01", "{pre} Alle Kollegen finden ___ gut.", PG("akk", ALL9), T("verb", "finden", "akk", "Bei „finden“ steht das Objekt im Akkusativ."), "A2", ["arbeit_projekt", "kultur"], slots={"pre": PRE_THING})
# dativ
D9 = ALL9
fr("pron.dat.helfen.team.01", "{pre} Der Chef hilft ___ bei der Planung.", PG("dat", D9), T("verb", "helfen", "dat"), "A1", ["arbeit_team"], slots={"pre": PRE()})
fr("pron.dat.frei.team.01", "{pre} Der Chef gibt ___ morgen frei.", PG("dat", D9), T("verb", "geben", "dat"), "A2", ["arbeit_team", "arbeit_homeoffice"], slots={"pre": PRE()})
fr("pron.dat.schicken.it.01", "{pre} Die Kollegin schickt ___ gleich die Datei.", PG("dat", D9), T("verb", "schicken", "dat"), "A2", ["arbeit_it", "arbeit_homeoffice"], slots={"pre": PRE()})
fr("pron.dat.raten.gesund.01", "{pre} Der Arzt rät ___ zu mehr Bewegung.", PG("dat", D9), T("verb", "raten", "dat"), "B1", ["gesundheit", "arbeit_gesundheit"], slots={"pre": PRE_MED})
fr("pron.dat.schmecken.essen.01", "{pre} Das Essen schmeckt ___ gut.", PG("dat", D9), T("verb", "schmecken", "dat"), "A1", ["essen"], slots={"pre": PRE_FOOD})
fr("pron.dat.gehoeren.alltag.01", "{pre} Die Jacke gehört ___ .", PG("dat", D9), T("verb", "gehören", "dat"), "A2", ["alltag", "arbeit_buero"], slots={"pre": PRE_PRIV})
# genitiv personal (formal register)
def GP(persons): return dict(type="pron", pron_type="personal", case="gen", person=list(persons))
fr("pron.gen.gedenken.team.01", "{pre} Wir gedenken ___ mit Respekt.", GP(["3sg_m", "3sg_f", "3pl"]), T("verb", "gedenken", "gen"), "C1", ["arbeit_team", "gesellschaft"], reg="formal",
   slots={"pre": {"3sg_m": "Er hat die Firma gegründet.", "3sg_f": "Sie war Mitgründerin der Firma.", "3pl": "Die Gründer der Firma sind gestorben."}})
fr("pron.gen.gedenken.verein.01", "{pre} Der Verein gedenkt ___ jedes Jahr.", GP(["3sg_m", "3sg_f", "3pl"]), T("verb", "gedenken", "gen"), "C1", ["gesellschaft", "kultur"], reg="formal",
   slots={"pre": {"3sg_m": "Unser Gründer ist vor zehn Jahren gestorben.", "3sg_f": "Unsere Gründerin ist vor zehn Jahren gestorben.", "3pl": "Unsere Gründer sind vor zehn Jahren gestorben."}})
fr("pron.gen.beduerfen.projekt.01", "{pre} Das Team bedarf ___ in dieser Phase.", GP(["1sg", "2sg", "3sg_m", "3sg_f", "3pl"]), T("verb", "bedürfen", "gen"), "C1", ["arbeit_projekt", "arbeit_recht"], reg="formal",
   slots={"pre": {"1sg": "", "2sg": "Hallo Lena!", "3sg_m": "Jonas leitet das Projekt.", "3sg_f": "Lena leitet das Projekt.", "3pl": "Die Experten kennen das Projekt gut."}})

# ---------------- Reflexivpronomen ----------------
def RG(case, persons): return dict(type="pron", pron_type="reflexive", case=case, person=list(persons))
def RS(a, b, third, d, e):
    r = {"1sg": a, "2sg": b}
    r.update(third)
    r.update({"1pl": d, "2pl": e})
    return r
def PL(slots): return list(slots["s"].keys())
RT_AKK = lambda v: dict(kind="verb", id=v, text_de=f"Bei „{v.replace('_', ' ')}“ steht „sich“ im Akkusativ.")
RT_DAT = lambda v: dict(kind="verb", id=v, text_de=f"Bei „{v.replace('_', ' ')}“ steht „sich“ im Dativ, denn es gibt noch ein Akkusativobjekt.")
def rf(id, text, case, verb, cefr, doms, a, b, third, d, e):
    sl_ = {"s": RS(a, b, third, d, e)}
    fr(id, text, RG(case, sl_["s"].keys()), (RT_AKK if case == "akk" else RT_DAT)(verb), cefr, doms, slots=sl_)
rf("refl.akk.freuen.alltag.01", "{s} ___ auf das Wochenende.", "akk", "sich_freuen", "A2", ["alltag", "arbeit_team"],
   "Ich freue", "Du freust", {"3sg_m": "Der Chef freut", "3sg_f": "Die Kollegin freut", "3sg_n": "Das Team freut"}, "Wir freuen", "Ihr freut")
rf("refl.akk.treffen.meeting.01", "{s} ___ jeden Montag mit dem Team zur Besprechung.", "akk", "sich_treffen", "A2", ["arbeit_meeting", "arbeit_team"],
   "Ich treffe", "Du triffst", {"3sg_n": "Das Team trifft", "3pl": "Die Kollegen treffen"}, "Wir treffen", "Ihr trefft")
rf("refl.akk.kuemmern.finanzen.01", "{s} ___ morgen um die Rechnung.", "akk", "sich_kümmern", "B1", ["arbeit_finanzen", "arbeit_kunden"],
   "Ich kümmere", "Du kümmerst", {"3sg_f": "Die Kollegin kümmert", "3sg_m": "Der Chef kümmert", "3pl": "Die Kollegen kümmern"}, "Wir kümmern", "Ihr kümmert")
rf("refl.akk.beeilen.mobil.01", "{s} ___ beeilen, der Zug fährt gleich.", "akk", "sich_beeilen", "A2", ["mobilitaet", "reisen"],
   "Ich muss", "Du musst", {"3sg_m": "Der Kollege muss", "3sg_f": "Die Chefin muss", "3pl": "Die Kinder müssen"}, "Wir müssen", "Ihr müsst")
rf("refl.akk.anmelden.bildung.01", "{s} ___ für den Kurs an.", "akk", "sich_anmelden", "A2", ["bildung", "behoerde"],
   "Ich melde", "Du meldest", {"3sg_f": "Die Kollegin meldet", "3sg_m": "Der Student meldet", "3pl": "Die Studenten melden"}, "Wir melden", "Ihr meldet")
rf("refl.akk.entspannen.gesund.01", "{s} ___ nach der Arbeit.", "akk", "sich_entspannen", "B1", ["arbeit_gesundheit", "freizeit"],
   "Ich entspanne", "Du entspannst", {"3sg_m": "Der Chef entspannt", "3sg_f": "Die Kollegin entspannt", "3pl": "Die Kollegen entspannen"}, "Wir entspannen", "Ihr entspannt")
rf("refl.akk.beschweren.kunden.01", "{s} ___ über die Lieferung.", "akk", "sich_beschweren", "B1", ["arbeit_kunden", "handel"],
   "Ich beschwere", "Du beschwerst", {"3sg_m": "Der Kunde beschwert", "3sg_f": "Die Kundin beschwert", "3pl": "Die Kunden beschweren"}, "Wir beschweren", "Ihr beschwert")
rf("refl.akk.bewerben.stelle.01", "{s} ___ um eine neue Stelle.", "akk", "sich_bewerben", "B1", ["arbeit_bewerbung", "bildung"],
   "Ich bewerbe", "Du bewirbst", {"3sg_f": "Die Kollegin bewirbt", "3sg_m": "Der Praktikant bewirbt", "3pl": "Die Praktikanten bewerben"}, "Wir bewerben", "Ihr bewerbt")
rf("refl.dat.merken.meeting.01", "{s} ___ den Termin.", "dat", "sich_merken", "B1", ["arbeit_meeting", "alltag"],
   "Ich merke", "Du merkst", {"3sg_m": "Der Chef merkt", "3sg_f": "Die Kollegin merkt", "3pl": "Die Kollegen merken"}, "Wir merken", "Ihr merkt")
rf("refl.dat.kaufen.tech.01", "{s} ___ einen neuen Laptop.", "dat", "sich_kaufen", "B1", ["tech", "arbeit_it"],
   "Ich kaufe", "Du kaufst", {"3sg_m": "Der Chef kauft", "3sg_f": "Die Kollegin kauft", "3pl": "Die Kollegen kaufen"}, "Wir kaufen", "Ihr kauft")
rf("refl.dat.ueberlegen.kunden.01", "{s} ___ das Angebot in Ruhe.", "dat", "sich_überlegen", "B1", ["arbeit_kunden", "einkauf"],
   "Ich überlege", "Du überlegst", {"3sg_m": "Der Kunde überlegt", "3sg_f": "Die Kundin überlegt", "3pl": "Die Kunden überlegen"}, "Wir überlegen", "Ihr überlegt")
rf("refl.dat.ansehen.projekt.01", "{s} ___ das Projekt noch einmal genau an.", "dat", "sich_ansehen", "B1", ["arbeit_projekt", "arbeit_recht"],
   "Ich sehe", "Du siehst", {"3sg_f": "Die Chefin sieht", "3sg_m": "Der Kollege sieht", "3pl": "Die Kollegen sehen"}, "Wir sehen", "Ihr seht")
rf("refl.dat.wuenschen.team.01", "{s} ___ mehr Zeit für die Familie.", "dat", "sich_wünschen", "B1", ["alltag", "arbeit_team"],
   "Ich wünsche", "Du wünschst", {"3sg_m": "Der Kollege wünscht", "3sg_f": "Die Kollegin wünscht", "3pl": "Die Kollegen wünschen"}, "Wir wünschen", "Ihr wünscht")

# ---------------- Relativpronomen ----------------
GN4 = ["m", "f", "n", "pl"]
def RLG(case): return dict(type="pron", pron_type="relative", case=case, gn=list(GN4))
def K(m, f, n, pl): return {"m": m, "f": f, "n": n, "pl": pl}
def K3(m, f, n, pl): return {"m": m, "f": f, "n": n, "pl": pl}
REL_T = {
 "nom": "Das Relativpronomen ist im Relativsatz das Subjekt des Verbs: Nominativ, auch wenn das Verb sonst einen Dativ hat. Genus und Numerus kommen vom Bezugswort.",
 "akk": "Das Relativpronomen ist im Relativsatz das Objekt des Verbs: Akkusativ. Genus und Numerus kommen vom Bezugswort.",
 "dat": "Das Relativpronomen steht im Relativsatz im Dativ. Genus und Numerus kommen vom Bezugswort.",
 "gen": "Das Relativpronomen zeigt den Besitzer: Genitiv. Genus und Numerus kommen vom Bezugswort.",
}
def RT(c): return dict(kind="construction", id="relativsatz", text_de=REL_T[c])
TEAM = K("Der Kollege", "Die Kollegin", "Das Teammitglied", "Die Kollegen")
KUN = K("Der Kunde", "Die Kundin", "Das Unternehmen", "Die Kunden")
BE = K("ist", "ist", "ist", "sind")
fr("rel.nom.team.01", "{ant}, ___ gestern {cl}, {be} sehr nett.", RLG("nom"), RT("nom"), "B1", ["arbeit_team"],
   slots={"ant": TEAM, "cl": K("angefangen hat", "angefangen hat", "angefangen hat", "angefangen haben"), "be": BE})
fr("rel.nom.kunden.01", "{ant}, ___ heute {cl}, {be} sehr wichtig.", RLG("nom"), RT("nom"), "B1", ["arbeit_kunden", "handel"],
   slots={"ant": KUN, "cl": K("anruft", "anruft", "anruft", "anrufen"), "be": BE})
fr("rel.nom.it.01", "{ant}, ___ seit Montag {cl}, {be} sehr schnell.", RLG("nom"), RT("nom"), "B1", ["arbeit_it", "tech"],
   slots={"ant": K("Der Server", "Die Software", "Das Programm", "Die Updates"), "cl": K("läuft", "läuft", "läuft", "laufen"), "be": BE})
fr("rel.akk.team.01", "{ant}, ___ ich gestern getroffen habe, {be} neu.", RLG("akk"), RT("akk"), "B1", ["arbeit_team", "arbeit_bewerbung"],
   slots={"ant": TEAM, "be": BE})
fr("rel.akk.buero.01", "{ant}, ___ wir gestern bekommen haben, {be} schon da.", RLG("akk"), RT("akk"), "B1", ["arbeit_buero", "handel"],
   slots={"ant": K("Der Drucker", "Die Rechnung", "Das Paket", "Die Unterlagen"), "be": BE})
fr("rel.akk.kunden.01", "{ant}, ___ wir morgen besuchen, {be} sehr zufrieden.", RLG("akk"), RT("akk"), "B1", ["arbeit_kunden"],
   slots={"ant": KUN, "be": BE})
fr("rel.dat.team.01", "{ant}, mit ___ ich oft zusammenarbeite, {be} sehr nett.", RLG("dat"), RT("dat"), "B1", ["arbeit_team", "arbeit_projekt"],
   slots={"ant": K("Der Kollege", "Die Kollegin", "Das Team", "Die Kollegen"), "be": BE})
fr("rel.dat.homeoffice.01", "{ant}, ___ ich die Datei schicke, {v} im Homeoffice.", RLG("dat"), RT("dat"), "B1", ["arbeit_homeoffice", "arbeit_it"],
   slots={"ant": K("Der Kollege", "Die Kollegin", "Das Team", "Die Kollegen"), "v": K("arbeitet", "arbeitet", "arbeitet", "arbeiten")})
fr("rel.dat.lernen.01", "{ant}, von ___ wir viel gelernt haben, {be} sehr hilfreich.", RLG("dat"), RT("dat"), "B2", ["bildung", "arbeit_team"],
   slots={"ant": K("Der Trainer", "Die Trainerin", "Das Seminar", "Die Kurse"), "be": BE})
fr("rel.gen.kunden.01", "{ant}, ___ Vertrag Ende Mai ausläuft, {v} uns an.", RLG("gen"), RT("gen"), "B2", ["arbeit_kunden", "arbeit_recht"], reg="formal",
   slots={"ant": KUN, "v": K("ruft", "ruft", "ruft", "rufen")})
fr("rel.gen.team.01", "{ant}, ___ Büro im Erdgeschoss liegt, {be} gerade im Urlaub.", RLG("gen"), RT("gen"), "B2", ["arbeit_team", "arbeit_buero"],
   slots={"ant": K("Der Kollege", "Die Kollegin", "Das Team", "Die Kollegen"), "be": BE})
fr("rel.gen.produkte.01", "{ant}, ___ Produkte wir kaufen, {v} in Hamburg.", RLG("gen"), RT("gen"), "B2", ["handel", "arbeit_nachhaltigkeit"], reg="formal",
   slots={"ant": K("Der Hersteller", "Die Firma", "Das Unternehmen", "Die Hersteller"), "v": K("sitzt", "sitzt", "sitzt", "sitzen")})

# ---------------- Possessivpronomen (alleinstehend) ----------------
def PPG(case, lemma): return dict(type="pron", pron_type="possessive", case=case, gn=list(GN4), lemma=[lemma])
POSS_T = {"nom": "Das Pronomen steht für das Bezugswort und ist Subjekt: Nominativ.",
          "akk": "Das Pronomen steht für das Bezugswort und ist Objekt: Akkusativ.",
          "dat": "Nach der Präposition (oder dem Verb) steht der Dativ. Das Pronomen richtet sich nach dem Bezugswort."}
def PT(c): return dict(kind="construction", id="possessivpronomen", text_de=POSS_T[c])
fr("poss.nom.suchen.01", "{q} – Nein, ___ {be} noch im Büro.", PPG("nom", "mein"), PT("nom"), "B1", ["alltag", "arbeit_buero"],
   slots={"q": K("Ist das dein Schlüssel?", "Ist das deine Tasche?", "Ist das dein Handy?", "Sind das deine Schlüssel?"), "be": K("liegt", "liegt", "liegt", "liegen")})
fr("poss.nom.zuhause.01", "{q} – Nein, ___ {be} noch zu Hause.", PPG("nom", "mein"), PT("nom"), "B1", ["alltag", "wohnen"],
   slots={"q": K("Ist das dein Rucksack?", "Ist das deine Jacke?", "Ist das dein Tablet?", "Sind das deine Schuhe?"), "be": K("liegt", "liegt", "liegt", "liegen")})
fr("poss.nom.it.01", "{q} – Nein, ___ {be} schon alt.", PPG("nom", "mein"), PT("nom"), "B1", ["arbeit_it", "tech"],
   slots={"q": K("Ist das dein Laptop?", "Ist das deine Tastatur?", "Ist das dein Telefon?", "Sind das deine Kopfhörer?"), "be": K("ist", "ist", "ist", "sind")})
fr("poss.akk.leihen.01", "{q} Kann ich ___ nehmen?", PPG("akk", "dein"), PT("akk"), "B1", ["alltag", "arbeit_buero"],
   slots={"q": K("Mein Schlüssel ist weg.", "Meine Karte ist weg.", "Mein Handy ist leer.", "Meine Stifte sind weg.")})
fr("poss.akk.benutzen.01", "{q} Darf ich ___ benutzen?", PPG("akk", "dein"), PT("akk"), "B1", ["arbeit_it", "tech"],
   slots={"q": K("Mein Laptop ist kaputt.", "Meine Maus ist kaputt.", "Mein Telefon ist kaputt.", "Meine Kopfhörer sind kaputt.")})
fr("poss.akk.vergessen.01", "{q} Kannst du mir ___ leihen?", PPG("akk", "dein"), PT("akk"), "B1", ["bildung", "freizeit"],
   slots={"q": K("Ich habe meinen Regenschirm vergessen.", "Ich habe meine Jacke vergessen.", "Ich habe mein Buch vergessen.", "Ich habe meine Stifte vergessen.")})
fr("poss.dat.arbeiten.01", "{q}, ich arbeite mit ___ .", PPG("dat", "mein"), PT("dat"), "B2", ["arbeit_homeoffice", "tech"],
   slots={"q": K("Du arbeitest mit deinem Laptop", "Du arbeitest mit deiner Tastatur", "Du arbeitest mit deinem Telefon", "Du arbeitest mit deinen Kopfhörern")})
fr("poss.dat.zufrieden.01", "{q}, und wir sind mit ___ zufrieden.", PPG("dat", "unser"), PT("dat"), "B2", ["arbeit_team", "arbeit_feedback"],
   slots={"q": K("Er ist mit seinem Chef zufrieden", "Er ist mit seiner Chefin zufrieden", "Er ist mit seinem Team zufrieden", "Er ist mit seinen Kollegen zufrieden")})
fr("poss.dat.einverstanden.01", "{q} Bist du auch mit ___ einverstanden?", PPG("dat", "mein"), PT("dat"), "B2", ["arbeit_meeting", "arbeit_projekt"],
   slots={"q": K("Ich bin mit deinem Vorschlag einverstanden.", "Ich bin mit deiner Idee einverstanden.", "Ich bin mit deinem Konzept einverstanden.", "Ich bin mit deinen Plänen einverstanden.")})

# ---------------- Demonstrativpronomen ----------------
def DG(case, gn=GN4): return dict(type="pron", pron_type="demonstrative", case=case, gn=list(gn))
DEM_T = {"nom": "Das Demonstrativpronomen steht für das Bezugswort und ist Subjekt: Nominativ.",
         "akk": "Das Demonstrativpronomen steht für das Bezugswort und ist Objekt: Akkusativ.",
         "dat": "Nach der Präposition steht der Dativ. Das Pronomen richtet sich nach dem Bezugswort.",
         "gen": "Das Pronomen zeigt den Besitzer: Genitiv („dessen“ oder „deren“)."}
def DT(c): return dict(kind="construction", id="demonstrativ", text_de=DEM_T[c])
fr("dem.nom.nett.01", "{q} ___ {be} sehr nett.", DG("nom"), DT("nom"), "B1", ["arbeit_team"],
   slots={"q": K("Kennst du den neuen Kollegen? – Ja,", "Kennst du die neue Kollegin? – Ja,", "Kennst du das neue Teammitglied? – Ja,", "Kennst du die neuen Kollegen? – Ja,"), "be": BE})
fr("dem.nom.buero.01", "{q} ___ {be} heute nicht im Büro.", DG("nom"), DT("nom"), "B1", ["arbeit_buero", "arbeit_homeoffice"],
   slots={"q": K("Der Chef? Nein,", "Meine Chefin? Nein,", "Das Team? Nein,", "Die Kollegen? Nein,"), "be": BE})
fr("dem.nom.fertig.01", "{q} ___ {be} schon fertig.", DG("nom"), DT("nom"), "B1", ["arbeit_projekt", "arbeit_recht"],
   slots={"q": K("Der Bericht? Ja,", "Die Präsentation? Ja,", "Das Angebot? Ja,", "Die Verträge? Ja,"), "be": BE})
fr("dem.akk.kennen.01", "{q} ___ kenne ich noch nicht.", DG("akk"), DT("akk"), "B1", ["arbeit_team", "arbeit_bewerbung"],
   slots={"q": K("Den neuen Chef? Nein,", "Die neue Kollegin? Nein,", "Das neue Team? Nein,", "Die neuen Kollegen? Nein,")})
fr("dem.akk.nehmen.01", "{q} ___ nehmen wir.", DG("akk"), DT("akk"), "B1", ["arbeit_projekt", "arbeit_kunden"],
   slots={"q": K("Den Vorschlag? Ja,", "Die Lösung? Ja,", "Das Angebot? Ja,", "Die Bedingungen? Ja,")})
fr("dem.akk.sehen.01", "{q} ___ habe ich gestern gesehen.", DG("akk"), DT("akk"), "B1", ["kultur", "freizeit"],
   slots={"q": K("Den Film? Ja,", "Die Ausstellung? Ja,", "Das Stück? Ja,", "Die Bilder? Ja,")})
fr("dem.dat.probleme.01", "{q} Mit ___ gibt es immer Probleme.", DG("dat"), DT("dat"), "B2", ["arbeit_it", "arbeit_buero"],
   slots={"q": K("Der Drucker?", "Die Software?", "Das Telefon?", "Die Geräte?")})
fr("dem.dat.zusammen.01", "{q} Mit ___ arbeite ich gern.", DG("dat"), DT("dat"), "B2", ["arbeit_team", "arbeit_kunden"],
   slots={"q": K("Der Kollege?", "Die Kundin?", "Das Team?", "Die Kunden?")})
fr("dem.dat.lernen.01", "{q} Von ___ habe ich viel gelernt.", DG("dat"), DT("dat"), "B2", ["bildung", "arbeit_team"],
   slots={"q": K("Der Trainer?", "Die Lehrerin?", "Das Seminar?", "Die Kurse?")})
fr("dem.gen.team.01", "{q} ___ Team sind heute nicht da.", DG("gen"), DT("gen"), "C1", ["arbeit_team", "arbeit_kunden"], reg="formal",
   slots={"q": K("Herr Weber und", "Frau Weber und", "Das Unternehmen und", "Die Kunden und")})
fr("dem.gen.familie.01", "{q} ___ Familie kommen zur Feier.", DG("gen"), DT("gen"), "C1", ["familie", "alltag"], reg="formal",
   slots={"q": K("Mein Bruder und", "Meine Schwester und", "Das Kind und", "Die Nachbarn und")})
fr("dem.gen.produkte.01", "{q} ___ Produkte sind sehr beliebt.", DG("gen"), DT("gen"), "C1", ["handel", "arbeit_kunden"], reg="formal",
   slots={"q": K("Der Hersteller und", "Die Firma und", "Das Unternehmen und", "Die Partner und")})
