"""Additional pronoun frames (broad cross-RC frames: one keyed frame covers every person / gender of its pronoun type) so that every
pronoun rule-context has >= 12 frames (docs/data-formats.md section 10.5). All carry number_cue {kind: fixed} (added in build_frames.py)."""
import seedlib as sl
import frames_src as fs
G = []
K = fs.K
ALL9, P8, P7 = fs.ALL9, fs.P8, fs.P7
def fr(id, text, gap, trig, cefr, doms, reg="neutral", slots=None, locked=True, direction=None):
    d = dict(id=id, text=text)
    if slots: d["slots"] = slots
    d.update(gap=gap, trigger=trig, cefr=cefr, domains=list(doms), register=reg, case_locked=locked, direction=direction)
    G.append(d)
def VV(sg, pl): return K(sg, sg, sg, pl)
def T(kind, i, case, text=None):
    if text: return dict(kind=kind, id=i, text_de=text)
    return sl.trigger((kind, i, None), dict(case=case))
CONS = lambda i, t: dict(kind="construction", id=i, text_de=t)
PRE, PG, GP = fs.PRE, fs.PG, fs.GP
SUBJ_P = fs.SUBJ_P

# ------------------------------------------------------------ personal, nominative
def conj(ich, du, er, wir, ihr): return dict(zip(ALL9, [ich, du, er, er, er, wir, ihr, wir, wir]))
NOMV = [
 ("pron.nom.ankommen.01", "{pre} Am Montag {v} ___ pünktlich im Büro an.", conj("komme", "kommst", "kommt", "kommen", "kommt"), P8, "A2", ["arbeit_buero", "arbeit_team"]),
 ("pron.nom.praesentation.01", "{pre} Morgen {v} ___ die Präsentation.", conj("halte", "hältst", "hält", "halten", "haltet"), P8, "B1", ["arbeit_meeting", "arbeit_projekt"]),
 ("pron.nom.sport.01", "{pre} Nach der Arbeit {v} ___ gern Sport.", conj("mache", "machst", "macht", "machen", "macht"), ALL9, "A1", ["alltag", "freizeit"]),
 ("pron.nom.bus.01", "{pre} Jeden Morgen {v} ___ den Bus.", conj("nehme", "nimmst", "nimmt", "nehmen", "nehmt"), ALL9, "A1", ["mobilitaet", "alltag"]),
 ("pron.nom.email.01", "{pre} Am Abend {v} ___ noch eine E-Mail.", conj("schreibe", "schreibst", "schreibt", "schreiben", "schreibt"), P8, "A2", ["arbeit_homeoffice", "arbeit_kunden"]),
 ("pron.nom.lesen.01", "{pre} Im Urlaub {v} ___ viel.", conj("lese", "liest", "liest", "lesen", "lest"), ALL9, "A1", ["reisen", "freizeit"]),
 ("pron.nom.helfen.01", "{pre} Bei Fragen {v} ___ gern.", conj("helfe", "hilfst", "hilft", "helfen", "helft"), P8, "A2", ["arbeit_team", "arbeit_kunden"]),
 ("pron.nom.kaffee.01", "{pre} In der Pause {v} ___ einen Kaffee.", conj("trinke", "trinkst", "trinkt", "trinken", "trinkt"), ALL9, "A1", ["arbeit_buero", "essen"]),
 ("pron.nom.abteilung.01", "{pre} Seit Montag {v} ___ in der neuen Abteilung.", conj("arbeite", "arbeitest", "arbeitet", "arbeiten", "arbeitet"), P8, "A2", ["arbeit_team", "arbeit_buero"]),
 ("pron.nom.gesund.01", "{pre} Zum Glück {v} ___ wieder gesund.", conj("bin", "bist", "ist", "sind", "seid"), ALL9, "A1", ["gesundheit", "alltag"]),
 ("pron.nom.zeit.01", "{pre} Morgen {v} ___ keine Zeit.", conj("habe", "hast", "hat", "haben", "habt"), P8, "A1", ["alltag", "arbeit_meeting"]),
 ("pron.nom.kino.01", "{pre} Am Freitag {v} ___ ins Kino.", conj("gehe", "gehst", "geht", "gehen", "geht"), ALL9, "A1", ["freizeit", "kultur"]),
 ("pron.nom.zug.01", "{pre} Heute {v} ___ mit dem Zug nach Köln.", conj("fahre", "fährst", "fährt", "fahren", "fahrt"), ALL9, "A1", ["mobilitaet", "reisen"]),
 ("pron.nom.pause.01", "{pre} Jetzt {v} ___ Pause.", conj("mache", "machst", "macht", "machen", "macht"), ALL9, "A1", ["arbeit_buero", "alltag"]),
 ("pron.nom.stadt.01", "{pre} Im Moment {v} ___ in der Stadt.", conj("bin", "bist", "ist", "sind", "seid"), ALL9, "A1", ["alltag", "freizeit"]),
]
for i, t, v, ps, c, d in NOMV:
    fr(i, t, PG("nom", ps), SUBJ_P, c, d, slots={"pre": PRE(), "v": {p: v[p] for p in ps}})

# ------------------------------------------------------------ personal, accusative
def ACC(i, t, verb, c, d, ps=ALL9, pre=None, trig=None):
    fr(i, t, PG("akk", ps), trig or T("verb", verb, "akk"), c, d, slots={"pre": pre or PRE()})
ACC("pron.akk.loben.team.01", "{pre} Die Chefin lobt ___ vor dem ganzen Team.", "loben", "B1", ["arbeit_feedback", "arbeit_team"], ALL9, trig=T("construction", "loben", "akk", "Bei „loben“ steht das Objekt im Akkusativ."))
ACC("pron.akk.fragen.meeting.01", "{pre} Der Kollege fragt ___ nach dem Termin.", "fragen", "A2", ["arbeit_meeting", "arbeit_team"], ALL9, trig=T("construction", "fragen", "akk", "Bei „fragen“ steht die Person im Akkusativ."))
ACC("pron.akk.einladen.feier.01", "{pre} Das Team lädt ___ zum Essen ein.", "einladen", "A2", ["arbeit_team", "freizeit"], ALL9)
ACC("pron.akk.einstellen.firma.01", "{pre} Die Firma stellt ___ im Mai ein.", "einstellen", "B1", ["arbeit_bewerbung", "arbeit_team"], ALL9)
ACC("pron.akk.sehen.cafe.01", "{pre} Der Kunde sieht ___ im Café.", "sehen", "A1", ["alltag", "arbeit_kunden"], ALL9)
ACC("pron.akk.begleiten.bahnhof.01", "{pre} Die Kollegin begleitet ___ zum Bahnhof.", "begleiten", "A2", ["reisen", "arbeit_kunden", "mobilitaet"], ALL9)
ACC("pron.akk.kontaktieren.hr.01", "{pre} Die Personalabteilung kontaktiert ___ bis Freitag.", "kontaktieren", "B1", ["arbeit_bewerbung", "behoerde"], ALL9, trig=T("construction", "kontaktieren", "akk", "Bei „kontaktieren“ steht das Objekt im Akkusativ."))
ACC("pron.akk.besuchen.sonntag.01", "{pre} Wir besuchen ___ am Sonntag.", "besuchen", "A1", ["familie", "freizeit"], ALL9)
ACC("pron.akk.hoeren.saal.01", "{pre} Im Saal hört die Kollegin ___ sehr gut.", "hören", "A1", ["arbeit_meeting", "kultur"], ALL9)
ACC("pron.akk.suchen.bahnhof.01", "{pre} Am Bahnhof sucht die Kollegin ___ schon lange.", "suchen", "A1", ["mobilitaet", "alltag"], ALL9)
ACC("pron.akk.moegen.kollegen.01", "{pre} Die Kollegen mögen ___ sehr.", "mögen", "A1", ["arbeit_team", "alltag"], ALL9)
ACC("pron.akk.informieren.chef.01", "{pre} Der Chef informiert ___ morgen.", "informieren", "A2", ["arbeit_team", "arbeit_projekt"], ALL9)
ACC("pron.akk.einladen.kino.01", "{pre} Meine Freunde laden ___ ins Kino ein.", "einladen", "A2", ["freizeit", "kultur"], ALL9)
ACC("pron.akk.sehen.montag.01", "{pre} Am Montag sieht die Chefin ___ im Büro.", "sehen", "A1", ["arbeit_buero", "arbeit_team"], ALL9)
ACC("pron.akk.finden.pause.01", "{pre} In der Pause findet die Kollegin ___ nicht.", "finden", "A1", ["arbeit_buero", "alltag"], ALL9)
ACC("pron.akk.kennen.nachbarn.01", "{pre} Die Nachbarn kennen ___ schon lange.", "kennen", "A1", ["alltag", "familie"], ALL9)
ACC("pron.akk.anrufen.abend.01", "{pre} Am Abend ruft die Mutter ___ an.", "anrufen", "A2", ["familie", "alltag"], ALL9)
ACC("pron.akk.vermissen.urlaub.01", "{pre} Im Urlaub vermissen alle ___ sehr.", "vermissen", "B1", ["familie", "arbeit_team", "reisen"], ALL9)

# ------------------------------------------------------------ personal, dative
def DAT(i, t, verb, c, d, ps=ALL9, pre=None, trig=None):
    fr(i, t, PG("dat", ps), trig or T("verb", verb, "dat"), c, d, slots={"pre": pre or PRE()})
DAT("pron.dat.zeigen.weg.01", "{pre} Die Kollegin zeigt ___ den Weg zum Büro.", "zeigen", "A1", ["arbeit_buero", "arbeit_team"], ALL9)
DAT("pron.dat.danken.arbeit.01", "{pre} Der Chef dankt ___ für die gute Arbeit.", "danken", "A2", ["arbeit_team", "arbeit_projekt"], ALL9)
DAT("pron.dat.gratulieren.geburtstag.01", "{pre} Das Team gratuliert ___ zum Geburtstag.", "gratulieren", "B1", ["arbeit_team", "familie"], ALL9)
DAT("pron.dat.antworten.kunden.01", "{pre} Die Kundin antwortet ___ sofort.", "antworten", "A2", ["arbeit_kunden", "arbeit_homeoffice"], ALL9)
DAT("pron.dat.gefallen.angebot.01", "{pre} Das Angebot gefällt ___ sehr.", "gefallen", "A2", ["arbeit_kunden", "einkauf"], ALL9, pre=PRE(**{"3sg_n": "Das Kind ist im Laden."}))
DAT("pron.dat.leihen.laptop.01", "{pre} Der Kollege leiht ___ seinen Laptop.", "leihen", "A2", ["arbeit_buero", "arbeit_it"], ALL9)
DAT("pron.dat.helfen.umzug.01", "{pre} Am Wochenende hilft die Nachbarin ___ beim Umzug.", "helfen", "A1", ["familie", "alltag"], ALL9)
DAT("pron.dat.schenken.buch.01", "{pre} Zum Geburtstag schenkt die Familie ___ ein Buch.", "schenken", "A1", ["familie", "freizeit"], ALL9)
DAT("pron.dat.schreiben.mail.01", "{pre} Heute schreibt die Chefin ___ eine E-Mail.", "schreiben", "A1", ["arbeit_buero", "alltag"], ALL9)
DAT("pron.dat.bringen.kaffee.01", "{pre} Der Kellner bringt ___ gleich den Kaffee.", "bringen", "A1", ["essen", "alltag"], ALL9)
DAT("pron.dat.schmecken.kantine.01", "{pre} Das Essen in der Kantine schmeckt ___ gut.", "schmecken", "A2", ["essen", "arbeit_buero"], ALL9)
DAT("pron.dat.anbieten.verkaeufer.01", "{pre} Der Verkäufer bietet ___ ein günstiges Angebot an.", "anbieten", "A2", ["einkauf", "arbeit_kunden"], ALL9)
DAT("pron.dat.zuhoeren.besprechung.01", "{pre} In der Besprechung hören alle ___ gut zu.", "zuhören", "A2", ["arbeit_meeting", "arbeit_team"], ALL9)
DAT("pron.dat.erklaeren.plan.01", "{pre} Die Ärztin erklärt ___ den Plan.", "erklären", "A2", ["gesundheit"], ALL9, pre=fs.PRE_MED)

# ------------------------------------------------------------ personal, genitive (formal / written)
GEN_PRE = {"1sg": "", "2sg": "Hallo Lena!", "3sg_m": "Jonas leitet das Projekt.", "3sg_f": "Lena leitet das Projekt.", "1pl": "", "2pl": "Hallo zusammen!", "3pl": "Die Experten leiten das Projekt.", "formal": "Guten Tag, Frau Weber."}
def GENP(i, t, trig, c, d, ps=P8, reg="formal"):
    fr(i, t, GP(ps), trig, c, d, reg=reg, slots={"pre": {p: GEN_PRE[p] for p in ps}})
GENP("pron.gen.erinnern.projekt.01", "{pre} Das Team erinnert sich ___ gern.", CONS("sich_erinnern", "Bei „sich erinnern“ kann der Genitiv stehen (gehoben): „sich seiner erinnern“."), "C1", ["arbeit_projekt", "arbeit_team"])
GENP("pron.gen.annehmen.team.01", "{pre} Die Chefin nimmt sich ___ an.", CONS("sich_annehmen", "Bei „sich annehmen“ steht der Genitiv."), "C1", ["arbeit_team", "arbeit_feedback"])
GENP("pron.gen.schaemen.fehler.01", "{pre} Er schämt sich ___ nicht.", CONS("sich_schämen", "Bei „sich schämen“ kann der Genitiv stehen (gehoben)."), "C1", ["arbeit_feedback", "gesellschaft"])
GENP("pron.gen.bedienen.planung.01", "{pre} Das Team bedient sich ___ bei der Planung.", T("verb", "sich_bedienen", "gen", "Bei „sich bedienen“ steht der Genitiv (gehoben)."), "C1", ["arbeit_projekt", "arbeit_recht"])
GENP("pron.gen.vergewissern.chef.01", "{pre} Der Chef vergewissert sich ___ .", T("verb", "sich_vergewissern", "gen", "Bei „sich vergewissern“ steht der Genitiv (gehoben)."), "C1", ["arbeit_projekt", "arbeit_recht"])
GENP("pron.gen.erfreuen.beliebt.01", "{pre} Die Gruppe erfreut sich ___ .", T("verb", "sich_erfreuen", "gen", "Bei „sich erfreuen“ steht der Genitiv (gehoben)."), "C1", ["gesellschaft", "kultur"])
GENP("pron.gen.statt.meeting.01", "{pre} Statt ___ kommt heute die Kollegin zum Treffen.", T("prep", "statt", "gen"), "B2", ["arbeit_meeting", "arbeit_team"], ps=["1sg", "2sg", "3sg_m", "1pl", "2pl", "3pl", "formal"], reg="neutral")
GENP("pron.gen.anstelle.vertretung.01", "{pre} Anstelle ___ nimmt die Chefin am Treffen teil.", CONS("anstelle", "Nach „anstelle“ steht der Genitiv."), "C1", ["arbeit_meeting", "arbeit_team"], ps=["1sg", "2sg", "3sg_m", "1pl", "2pl", "3pl", "formal"])
GENP("pron.gen.sicher.sein.01", "{pre} Das Team ist sich ___ sicher.", CONS("sicher_sein", "Bei „sich sicher sein“ kann der Genitiv stehen (gehoben)."), "C1", ["arbeit_projekt", "arbeit_recht"])
GENP("pron.gen.beduerfen.kind.01", "{pre} Das Kind bedarf ___ in dieser Zeit.", T("verb", "bedürfen", "gen"), "C1", ["familie", "gesundheit"])

# ------------------------------------------------------------ reflexive
RG, RS = fs.RG, fs.RS
def rf(id, text, case, verb, cefr, doms, a, b, third, d, e, trig=None):
    s_ = RS(a, b, third, d, e)
    fr(id, text, RG(case, s_.keys()), trig or (fs.RT_AKK if case == "akk" else fs.RT_DAT)(verb), cefr, doms, slots={"s": s_})
RSD = lambda v: CONS(v, "Hier steht „sich“ im Dativ, denn es gibt noch ein Akkusativobjekt.")
rf("refl.akk.vorbereiten.gespraech.01", "{s} ___ auf das Gespräch vor.", "akk", "sich_vorbereiten", "B1", ["arbeit_bewerbung", "arbeit_meeting"],
   "Ich bereite", "Du bereitest", {"3sg_m": "Der Bewerber bereitet", "3sg_f": "Die Bewerberin bereitet", "3pl": "Die Bewerber bereiten"}, "Wir bereiten", "Ihr bereitet")
rf("refl.akk.vorstellen.team.01", "{s} ___ im neuen Team vor.", "akk", "sich_vorstellen", "A2", ["arbeit_team", "arbeit_bewerbung"],
   "Ich stelle", "Du stellst", {"3sg_m": "Der Praktikant stellt", "3sg_f": "Die Praktikantin stellt", "3pl": "Die Praktikanten stellen"}, "Wir stellen", "Ihr stellt")
rf("refl.akk.entscheiden.angebot.01", "{s} ___ heute für das neue Angebot.", "akk", "sich_entscheiden", "B1", ["arbeit_kunden", "einkauf"],
   "Ich entscheide", "Du entscheidest", {"3sg_m": "Der Chef entscheidet", "3sg_f": "Die Kundin entscheidet", "3pl": "Die Kunden entscheiden"}, "Wir entscheiden", "Ihr entscheidet")
rf("refl.akk.aergern.laerm.01", "{s} ___ jeden Tag über den Lärm.", "akk", "sich_ärgern", "B1", ["arbeit_buero", "stadt", "wohnen"],
   "Ich ärgere", "Du ärgerst", {"3sg_m": "Der Nachbar ärgert", "3sg_f": "Die Nachbarin ärgert", "3pl": "Die Nachbarn ärgern"}, "Wir ärgern", "Ihr ärgert")
rf("refl.akk.verspaeten.zug.01", "{s} ___ heute leider ein wenig.", "akk", "sich_verspäten", "A2", ["mobilitaet", "arbeit_meeting"],
   "Ich verspäte", "Du verspätest", {"3sg_m": "Der Kollege verspätet", "3sg_f": "Die Kollegin verspätet", "3pl": "Die Kollegen verspäten"}, "Wir verspäten", "Ihr verspätet")
rf("refl.akk.waschen.essen.01", "{s} ___ vor dem Essen.", "akk", "sich_waschen", "A1", ["alltag", "essen", "gesundheit"],
   "Ich wasche", "Du wäschst", {"3sg_m": "Der Junge wäscht", "3sg_f": "Die Schwester wäscht", "3sg_n": "Das Kind wäscht", "3pl": "Die Kinder waschen"}, "Wir waschen", "Ihr wascht")
rf("refl.dat.notieren.termin.01", "{s} ___ den Termin im Kalender.", "dat", "sich_notieren", "B1", ["arbeit_meeting", "alltag"],
   "Ich notiere", "Du notierst", {"3sg_m": "Der Chef notiert", "3sg_f": "Die Kollegin notiert", "3pl": "Die Kollegen notieren"}, "Wir notieren", "Ihr notiert")
rf("refl.dat.goennen.pause.01", "{s} ___ eine kurze Pause.", "dat", "sich_gönnen", "B1", ["arbeit_buero", "arbeit_gesundheit", "freizeit"],
   "Ich gönne", "Du gönnst", {"3sg_m": "Der Chef gönnt", "3sg_f": "Die Kollegin gönnt", "3pl": "Die Kollegen gönnen"}, "Wir gönnen", "Ihr gönnt")
rf("refl.dat.leisten.laptop.01", "{s} ___ keinen neuen Laptop leisten.", "dat", "sich_leisten", "B2", ["geld", "einkauf", "bildung"],
   "Ich kann", "Du kannst", {"3sg_m": "Der Student kann", "3sg_f": "Die Studentin kann", "3pl": "Die Studenten können"}, "Wir können", "Ihr könnt")
rf("refl.dat.waschen.haende.01", "{s} ___ die Hände.", "dat", "sich_waschen", "A1", ["alltag", "gesundheit", "essen"],
   "Ich wasche", "Du wäschst", {"3sg_m": "Der Junge wäscht", "3sg_f": "Die Schwester wäscht", "3sg_n": "Das Kind wäscht", "3pl": "Die Kinder waschen"}, "Wir waschen", "Ihr wascht")
rf("refl.dat.vorstellen.stelle.01", "{s} ___ die neue Stelle ganz anders vor.", "dat", "sich_vorstellen", "B1", ["arbeit_bewerbung", "arbeit_team"],
   "Ich stelle", "Du stellst", {"3sg_m": "Der Bewerber stellt", "3sg_f": "Die Bewerberin stellt", "3pl": "Die Bewerber stellen"}, "Wir stellen", "Ihr stellt")
rf("refl.dat.vorbereiten.fruehstueck.01", "{s} ___ ein kleines Frühstück vor.", "dat", "sich_vorbereiten", "A2", ["essen", "alltag"],
   "Ich bereite", "Du bereitest", {"3sg_m": "Der Chef bereitet", "3sg_f": "Die Kollegin bereitet", "3pl": "Die Kollegen bereiten"}, "Wir bereiten", "Ihr bereitet")
rf("refl.dat.holen.kaffee.01", "{s} ___ einen Kaffee.", "dat", "sich_holen", "A1", ["arbeit_buero", "essen"],
   "Ich hole", "Du holst", {"3sg_m": "Der Chef holt", "3sg_f": "Die Kollegin holt", "3pl": "Die Kollegen holen"}, "Wir holen", "Ihr holt", trig=RSD("sich_holen"))
rf("refl.dat.sorgen.zukunft.01", "{s} ___ Sorgen um die Zukunft.", "dat", "sich_machen", "B1", ["gesellschaft", "familie", "arbeit_gesundheit"],
   "Ich mache", "Du machst", {"3sg_m": "Der Chef macht", "3sg_f": "Die Kollegin macht", "3pl": "Die Kollegen machen"}, "Wir machen", "Ihr macht", trig=RSD("sich_machen"))

# ------------------------------------------------------------ relative pronouns (keyed by gn of the antecedent)
RLG, RT = fs.RLG, fs.RT
P1 = K("Der Kollege", "Die Kollegin", "Das Teammitglied", "Die Kollegen")
P2 = K("Der Kunde", "Die Kundin", "Das Unternehmen", "Die Kunden")
P3 = K("Der Praktikant", "Die Praktikantin", "Das Kind", "Die Praktikanten")
P6 = K("Der Mitarbeiter", "Die Mitarbeiterin", "Das Teammitglied", "Die Mitarbeiter")
P5 = K("Der Nachbar", "Die Nachbarin", "Das Mädchen", "Die Nachbarn")
H1 = K("Der Hersteller", "Die Firma", "Das Unternehmen", "Die Hersteller")
D1 = K("Der Drucker", "Die Software", "Das Programm", "Die Geräte")
D2 = K("Der Vertrag", "Die Rechnung", "Das Angebot", "Die Unterlagen")
D3 = K("Der Laptop", "Die Kamera", "Das Handy", "Die Kopfhörer")
E1 = K("Der Workshop", "Die Schulung", "Das Seminar", "Die Treffen")
L1 = K("Der Raum", "Die Kantine", "Das Büro", "Die Räume")
M1 = K("Der Brief", "Die E-Mail", "Das Formular", "Die Nachrichten")
F1 = K("Der Salat", "Die Suppe", "Das Brot", "Die Brötchen")
B1_ = K("Der Bericht", "Die Präsentation", "Das Konzept", "Die Ergebnisse")
A1_ = K("Der Artikel", "Die Studie", "Das Buch", "Die Berichte")
PL1 = K("Der Plan", "Die Idee", "Das Projekt", "Die Ziele")
BE = fs.BE
# several antecedents per gender / number: the same frame then yields several sentence texts
EXTANT = {
 id(P1): K(["Der Kollege", "Der Mitarbeiter", "Der Experte"], ["Die Kollegin", "Die Mitarbeiterin", "Die Expertin"], ["Das Teammitglied", "Das Team"], ["Die Kollegen", "Die Mitarbeiter", "Die Experten"]),
 id(P6): K(["Der Mitarbeiter", "Der Kollege", "Der Praktikant"], ["Die Mitarbeiterin", "Die Kollegin", "Die Praktikantin"], ["Das Teammitglied", "Das Team"], ["Die Mitarbeiter", "Die Kollegen", "Die Praktikanten"]),
 id(P2): K(["Der Kunde", "Der Lieferant", "Der Partner"], ["Die Kundin", "Die Lieferantin", "Die Partnerin"], ["Das Unternehmen", "Das Geschäft"], ["Die Kunden", "Die Lieferanten", "Die Partner"]),
 id(D1): K(["Der Drucker", "Der Computer", "Der Server"], ["Die Software", "Die App", "Die Kamera"], ["Das Programm", "Das Gerät", "Das System"], ["Die Geräte", "Die Programme", "Die Systeme"]),
}
def REL(case, id_, text, cefr, doms, reg="neutral", **slots):
    if "ant" in slots: slots["ant"] = EXTANT.get(id(slots["ant"]), slots["ant"])
    fr(id_, text, RLG(case), RT(case), cefr, doms, reg=reg, slots=slots)
# nominative
REL("nom", "rel.nom.antworten.01", "{ant}, ___ schnell {cl}, {be} sehr zuverlässig.", "B1", ["arbeit_kunden", "handel"], ant=P2, cl=VV("antwortet", "antworten"), be=BE)
REL("nom", "rel.nom.kommen.01", "{ant}, ___ morgen {cl}, {be} schon eingeladen.", "B1", ["arbeit_team", "arbeit_meeting"], ant=P1, cl=VV("kommt", "kommen"), be=BE)
REL("nom", "rel.nom.liefern.01", "{ant}, ___ pünktlich {cl}, {be} immer willkommen.", "B1", ["handel", "arbeit_kunden"], ant=H1, cl=VV("liefert", "liefern"), be=BE)
REL("nom", "rel.nom.passen.01", "{ant}, ___ gut zu uns {cl}, {be} schwer zu finden.", "B1", ["arbeit_bewerbung", "arbeit_team"], ant=P1, cl=VV("passt", "passen"), be=BE)
REL("nom", "rel.nom.starten.01", "{ant}, ___ nächste Woche {cl}, {be} schon bekannt.", "B1", ["arbeit_meeting", "bildung"], ant=E1, cl=VV("startet", "starten"), be=BE)
REL("nom", "rel.nom.arbeiten.01", "{ant}, ___ im Büro {cl}, {be} sehr hilfreich.", "B1", ["arbeit_team", "arbeit_buero"], ant=P1, cl=VV("arbeitet", "arbeiten"), be=BE)
REL("nom", "rel.nom.liegen.01", "{ant}, ___ seit Montag auf dem Tisch {cl}, {be} wichtig.", "B1", ["arbeit_buero", "arbeit_projekt"], ant=B1_, cl=VV("liegt", "liegen"), be=BE)
REL("nom", "rel.nom.helfen.01", "{ant}, ___ uns oft {cl}, {be} sehr nett.", "B1", ["arbeit_team"], ant=P1, cl=VV("hilft", "helfen"), be=BE)
REL("nom", "rel.nom.beginnen.01", "{ant}, ___ heute früher {cl}, {be} bis zwölf Uhr geplant.", "B1", ["arbeit_meeting", "bildung"], ant=E1, cl=VV("beginnt", "beginnen"), be=BE)
REL("nom", "rel.nom.funktionieren.01", "{ant}, ___ nicht mehr {cl}, {be} ein Problem für uns.", "B1", ["arbeit_it", "arbeit_buero"], ant=D1, cl=VV("funktioniert", "funktionieren"), be=BE)
REL("nom", "rel.nom.anrufen.01", "{ant}, ___ jeden Morgen {cl}, {be} sehr freundlich.", "B1", ["arbeit_kunden"], ant=P2, cl=VV("anruft", "anrufen"), be=BE)
REL("nom", "rel.nom.warten.01", "{ant}, ___ im Flur {cl}, {be} neu im Team.", "B1", ["arbeit_team", "arbeit_bewerbung"], ant=P3, cl=VV("wartet", "warten"), be=BE)
REL("nom", "rel.nom.kosten.01", "{ant}, ___ so viel {cl}, {be} leider zu teuer.", "B1", ["arbeit_finanzen", "einkauf"], ant=D3, cl=VV("kostet", "kosten"), be=BE)
REL("nom", "rel.nom.ankommen.01", "{ant}, ___ gestern {cl}, {be} schon beantwortet.", "B1", ["arbeit_buero", "arbeit_kunden"], ant=M1, cl=K("angekommen ist", "angekommen ist", "angekommen ist", "angekommen sind"), be=BE)
# accusative
REL("akk", "rel.akk.kennen.01", "{ant}, ___ ich schon lange kenne, {be} sehr zuverlässig.", "B1", ["arbeit_team", "alltag"], ant=P1, be=BE)
REL("akk", "rel.akk.suchen.01", "{ant}, ___ wir seit Wochen suchen, {be} leider nicht da.", "B1", ["arbeit_buero", "arbeit_it"], ant=D3, be=BE)
REL("akk", "rel.akk.freundtipp.01", "{ant}, ___ mir ein Freund empfohlen hat, {be} wirklich gut.", "B1", ["medien", "bildung", "freizeit"], ant=A1_, be=BE)
REL("akk", "rel.akk.planen.01", "{ant}, ___ wir gerade planen, {be} sehr wichtig.", "B1", ["arbeit_meeting", "arbeit_projekt"], ant=E1, be=BE)
REL("akk", "rel.akk.abholen.01", "{ant}, ___ ich morgen abhole, {be} schon unterwegs.", "B1", ["arbeit_kunden", "mobilitaet"], ant=P2, be=BE)
REL("akk", "rel.akk.treffen.01", "{ant}, ___ ich oft treffe, {be} sehr nett.", "B1", ["arbeit_team", "alltag"], ant=P1, be=BE)
REL("akk", "rel.akk.einstellen.01", "{ant}, ___ wir letzte Woche eingestellt haben, {be} schon sehr gut.", "B1", ["arbeit_bewerbung", "arbeit_team"], ant=P6, be=BE)
REL("akk", "rel.akk.lesen.01", "{ant}, ___ ich gestern gelesen habe, {be} sehr interessant.", "B1", ["medien", "bildung", "freizeit"], ant=A1_, be=BE)
REL("akk", "rel.akk.bestellen.01", "{ant}, ___ wir bestellt haben, {be} noch nicht da.", "B1", ["arbeit_buero", "handel", "arbeit_it"], ant=D3, be=BE)
REL("akk", "rel.akk.essen.01", "{ant}, ___ ich gern esse, {be} heute im Angebot.", "B1", ["essen", "einkauf"], ant=F1, be=BE)
REL("akk", "rel.akk.besichtigen.01", "{ant}, ___ wir morgen besichtigen, {be} sehr groß.", "B1", ["wohnen", "arbeit_buero"], ant=L1, be=BE)
REL("akk", "rel.akk.anrufen.01", "{ant}, ___ ich gestern angerufen habe, {be} heute nicht erreichbar.", "B1", ["arbeit_kunden"], ant=P2, be=BE)
REL("akk", "rel.akk.brauchen.01", "{ant}, ___ wir dringend brauchen, {be} noch nicht fertig.", "B1", ["arbeit_projekt", "arbeit_meeting"], ant=PL1, be=BE)
REL("akk", "rel.akk.zeigen.01", "{ant}, ___ du mir gezeigt hast, {be} sehr praktisch.", "B1", ["arbeit_it", "arbeit_buero"], ant=D1, be=BE)
# dative
REL("dat", "rel.dat.schicken.01", "{ant}, ___ ich die Datei geschickt habe, {be} im Urlaub.", "B1", ["arbeit_homeoffice", "arbeit_team"], ant=P1, be=BE)
REL("dat", "rel.dat.verdanken.01", "{ant}, ___ wir viel verdanken, {v} bald in den Ruhestand.", "B2", ["arbeit_team", "arbeit_feedback"], ant=P1, v=VV("geht", "gehen"))
REL("dat", "rel.dat.gefallen.01", "{ant}, ___ der Vorschlag gefällt, {v} heute den Vertrag.", "B2", ["arbeit_kunden", "arbeit_recht"], ant=P2, v=VV("unterschreibt", "unterschreiben"))
REL("dat", "rel.dat.telefonieren.01", "{ant}, mit ___ ich oft telefoniere, {be} sehr hilfsbereit.", "B1", ["arbeit_kunden", "arbeit_team"], ant=P2, be=BE)
REL("dat", "rel.dat.arbeiten.01", "{ant}, bei ___ ich im Sommer arbeite, {be} sehr bekannt.", "B1", ["arbeit_bewerbung", "arbeit_kunden"], ant=P2, be=BE)
REL("dat", "rel.dat.lernen.02", "{ant}, von ___ ich viel gelernt habe, {be} jetzt Chef.", "B1", ["bildung", "arbeit_team"], ant=P1, be=BE)
REL("dat", "rel.dat.fahren.01", "{ant}, zu ___ wir morgen fahren, {v} weit entfernt.", "B1", ["arbeit_kunden", "reisen"], ant=P2, v=VV("wohnt", "wohnen"))
REL("dat", "rel.dat.sitzen.01", "{ant}, neben ___ ich sitze, {be} oft am Telefon.", "B1", ["arbeit_buero", "arbeit_team"], ant=P1, be=BE)
REL("dat", "rel.dat.gratulieren.01", "{ant}, ___ ich gratuliere, {v} heute dreißig.", "B1", ["arbeit_team", "familie"], ant=P1, v=VV("wird", "werden"))
# genitive
REL("gen", "rel.gen.name.01", "{ant}, ___ Name ich vergessen habe, {be} gestern hier gewesen.", "B2", ["arbeit_team", "arbeit_kunden"], ant=P1, be=BE)
REL("gen", "rel.gen.buero.01", "{ant}, ___ Büro im dritten Stock liegt, {be} heute nicht da.", "B2", ["arbeit_buero", "arbeit_team"], ant=P1, be=BE)
REL("gen", "rel.gen.vortrag.01", "{ant}, ___ Vortrag uns begeistert hat, {be} morgen wieder hier.", "B2", ["arbeit_meeting", "bildung"], ant=P1, be=BE)
REL("gen", "rel.gen.chef.01", "{ant}, ___ Chef gerade im Urlaub ist, {be} heute im Homeoffice.", "B2", ["arbeit_homeoffice", "arbeit_team"], ant=P1, be=BE)
REL("gen", "rel.gen.angebot.01", "{ant}, ___ Angebot am günstigsten war, {be} jetzt unser Partner.", "B2", ["handel", "arbeit_kunden"], ant=H1, be=BE)
REL("gen", "rel.gen.auto.01", "{ant}, ___ Auto vor dem Haus steht, {be} gerade im Meeting.", "B2", ["arbeit_buero", "mobilitaet"], ant=P1, be=BE)
REL("gen", "rel.gen.idee.01", "{ant}, ___ Idee uns gefallen hat, {be} jetzt im Projekt.", "B2", ["arbeit_projekt", "arbeit_meeting"], ant=P1, be=BE)
REL("gen", "rel.gen.telefon.01", "{ant}, ___ Telefon ständig klingelt, {be} sehr beschäftigt.", "B2", ["arbeit_buero", "arbeit_kunden"], ant=P1, be=BE)
REL("gen", "rel.gen.bestellung.01", "{ant}, ___ Bestellung gestern angekommen ist, {be} sehr zufrieden.", "B2", ["arbeit_kunden", "handel"], ant=P2, be=BE)
REL("gen", "rel.gen.kinder.01", "{ant}, ___ Kinder hier spielen, {be} sehr freundlich.", "B2", ["wohnen", "familie"], ant=P5, be=BE)
REL("gen", "rel.gen.meinung.01", "{ant}, ___ Meinung wir schätzen, {be} neu im Team.", "B2", ["arbeit_team", "arbeit_feedback"], ant=P1, be=BE)
REL("gen", "rel.gen.erfolg.01", "{ant}, ___ Erfolg uns überrascht hat, {be} noch jung.", "B2", ["arbeit_feedback", "arbeit_team"], ant=P3, be=BE)
REL("gen", "rel.gen.software.01", "{ant}, ___ Software wir nutzen, {be} aus Deutschland.", "B2", ["arbeit_it", "handel"], ant=H1, be=BE)
REL("gen", "rel.gen.arbeit.01", "{ant}, ___ Arbeit alle loben, {v} nächste Woche eine Prämie.", "B2", ["arbeit_feedback", "arbeit_finanzen"], ant=P1, v=VV("bekommt", "bekommen"))

# ------------------------------------------------------------ possessive pronouns, stand-alone
PPG, PT = fs.PPG, fs.PT
def POSS(case, id_, text, lemma, cefr, doms, q, **more):
    sl_ = {"q": q}; sl_.update(more)
    fr(id_, text, PPG(case, lemma), PT(case), cefr, doms, slots=sl_)
# nominative ("mein-" answering "dein-")
POSS("nom", "poss.nom.lager.01", "{q} – Nein, ___ {be} im Lager.", "mein", "A2", ["arbeit_buero", "wohnen"],
     K("Ist das dein Stuhl?", "Ist das deine Lampe?", "Ist das dein Regal?", "Sind das deine Stühle?"), be=K("steht", "steht", "steht", "stehen"))
POSS("nom", "poss.nom.tisch.01", "{q} – Nein, ___ {be} noch auf dem Tisch.", "mein", "A2", ["arbeit_buero", "alltag"],
     K("Ist das dein Brief?", "Ist das deine Karte?", "Ist das dein Buch?", "Sind das deine Briefe?"), be=K("liegt", "liegt", "liegt", "liegen"))
POSS("nom", "poss.nom.morgen.01", "{q} – Nein, ___ {be} erst morgen dran.", "mein", "B1", ["arbeit_projekt", "arbeit_meeting"],
     K("Ist das dein Termin?", "Ist das deine Aufgabe?", "Ist das dein Projekt?", "Sind das deine Aufgaben?"), be=BE)
POSS("nom", "poss.nom.drueben.01", "{q} – Nein, ___ {be} dort drüben.", "mein", "A2", ["alltag", "mobilitaet"],
     K("Ist das dein Rucksack?", "Ist das deine Tasche?", "Ist das dein Auto?", "Sind das deine Schuhe?"), be=BE)
POSS("nom", "poss.nom.meeting.01", "{q} – Nein, ___ {be} gerade im Meeting.", "mein", "B1", ["arbeit_team", "arbeit_meeting"],
     K("Ist das dein Chef?", "Ist das deine Kollegin?", "Ist das dein Team?", "Sind das deine Kollegen?"), be=BE)
POSS("nom", "poss.nom.weg.01", "{q} – Nein, ___ {be} schon weg.", "mein", "A2", ["essen", "arbeit_buero"],
     K("Ist das dein Kaffee?", "Ist das deine Suppe?", "Ist das dein Brot?", "Sind das deine Brötchen?"), be=BE)
POSS("nom", "poss.nom.schrank.01", "{q} – Nein, ___ {be} im Schrank.", "mein", "A2", ["arbeit_buero", "wohnen"],
     K("Ist das dein Ordner?", "Ist das deine Mappe?", "Ist das dein Heft?", "Sind das deine Hefte?"), be=BE)
POSS("nom", "poss.nom.fertig.01", "{q} – Nein, ___ {be} noch nicht fertig.", "mein", "B1", ["arbeit_projekt", "arbeit_meeting"],
     K("Ist das dein Bericht?", "Ist das deine Präsentation?", "Ist das dein Konzept?", "Sind das deine Folien?"), be=BE)
POSS("nom", "poss.nom.klein.01", "{q} – Nein, ___ {be} viel kleiner.", "mein", "B1", ["wohnen", "alltag"],
     K("Ist das dein Garten?", "Ist das deine Wohnung?", "Ist das dein Haus?", "Sind das deine Zimmer?"), be=BE)
# accusative ("dein-" answering "mein-")
POSS("akk", "poss.akk.nehmen.01", "{q} Darf ich ___ nehmen?", "dein", "B1", ["arbeit_buero", "alltag"],
     K("Mein Stuhl ist kaputt.", "Meine Lampe ist kaputt.", "Mein Telefon ist kaputt.", "Meine Stifte sind kaputt."))
POSS("akk", "poss.akk.benutzen.02", "{q} Darf ich ___ kurz benutzen?", "dein", "B1", ["arbeit_it", "tech"],
     K("Mein Computer ist kaputt.", "Meine Maus ist kaputt.", "Mein Handy ist kaputt.", "Meine Kopfhörer sind kaputt."))
POSS("akk", "poss.akk.dabei.01", "{q} Hast du ___ dabei?", "dein", "B1", ["arbeit_buero", "alltag", "bildung"],
     K("Ich brauche einen Stift.", "Ich brauche eine Karte.", "Ich brauche ein Ladekabel.", "Ich brauche Kopfhörer."))
POSS("akk", "poss.akk.mitnehmen.01", "{q} Kann ich ___ mitnehmen?", "dein", "B1", ["reisen", "alltag"],
     K("Mein Koffer ist zu klein.", "Meine Tasche ist zu klein.", "Mein Auto ist zu klein.", "Meine Koffer sind zu klein."))
POSS("akk", "poss.akk.gesehen.01", "{q} Ich habe ___ nicht gesehen.", "dein", "B1", ["alltag", "arbeit_buero"],
     K("Wo ist dein Hut?", "Wo ist deine Mütze?", "Wo ist dein Handy?", "Wo sind deine Handschuhe?"))
POSS("akk", "poss.akk.besser.01", "{q} Ich finde ___ besser.", "dein", "B1", ["arbeit_projekt", "arbeit_finanzen", "arbeit_meeting"],
     K("Mein Plan ist zu teuer.", "Meine Idee ist zu teuer.", "Mein Angebot ist zu teuer.", "Meine Preise sind zu hoch."))
POSS("akk", "poss.akk.kennen.01", "{q} Ich kenne ___ noch nicht.", "dein", "B1", ["arbeit_team", "familie"],
     K("Das ist mein Kollege.", "Das ist meine Chefin.", "Das ist mein Team.", "Das sind meine Freunde."))
POSS("akk", "poss.akk.zeigen.01", "{q} Zeig mir bitte ___ .", "dein", "B1", ["kultur", "freizeit", "familie"],
     K("Das ist mein Bild.", "Das ist meine Zeichnung.", "Das ist mein Foto.", "Das sind meine Fotos."))
POSS("akk", "poss.akk.lesen.01", "{q} Kann ich ___ später lesen?", "dein", "B2", ["arbeit_projekt", "arbeit_feedback"],
     K("Hier ist mein Bericht.", "Hier ist meine Zusammenfassung.", "Hier ist mein Konzept.", "Hier sind meine Notizen."))
# dative ("mein-" in the second half)
POSS("dat", "poss.dat.fahren.01", "{q}, und ich komme mit ___ .", "mein", "B2", ["mobilitaet", "arbeit_buero", "familie"],
     K("Du kommst mit deinem Fahrrad", "Du kommst mit deiner Bahn", "Du kommst mit deinem Auto", "Du kommst mit deinen Kindern"))
POSS("dat", "poss.dat.sprechen.01", "{q}, und ich spreche mit ___ .", "mein", "B2", ["arbeit_team", "arbeit_meeting"],
     K("Du sprichst mit deinem Chef", "Du sprichst mit deiner Chefin", "Du sprichst mit deinem Team", "Du sprichst mit deinen Kollegen"))
POSS("dat", "poss.dat.rechnen.01", "{q}, und ich rechne mit ___ .", "mein", "B2", ["arbeit_finanzen", "arbeit_it"],
     K("Du rechnest mit deinem Taschenrechner", "Du rechnest mit deiner Tabelle", "Du rechnest mit deinem Programm", "Du rechnest mit deinen Zahlen"))
POSS("dat", "poss.dat.zufrieden.02", "{q}, und ich bin mit ___ nicht zufrieden.", "mein", "B2", ["arbeit_feedback", "arbeit_team"],
     K("Du bist mit deinem Lohn zufrieden", "Du bist mit deiner Arbeit zufrieden", "Du bist mit deinem Team zufrieden", "Du bist mit deinen Aufgaben zufrieden"))
POSS("dat", "poss.dat.helfen.01", "{q}, und ich helfe ___ .", "mein", "B2", ["familie", "alltag"],
     K("Du hilfst deinem Bruder", "Du hilfst deiner Schwester", "Du hilfst deinem Kind", "Du hilfst deinen Eltern"))
POSS("dat", "poss.dat.danken.01", "{q}, und ich danke ___ auch.", "mein", "B2", ["arbeit_team", "arbeit_kunden"],
     K("Du dankst deinem Chef", "Du dankst deiner Kollegin", "Du dankst deinem Team", "Du dankst deinen Kunden"))
POSS("dat", "poss.dat.wohnen.01", "{q}, und ich wohne bei ___ .", "mein", "B2", ["wohnen", "familie"],
     K("Du wohnst bei deinem Freund", "Du wohnst bei deiner Freundin", "Du wohnst bei deinem Kind", "Du wohnst bei deinen Eltern"))
POSS("dat", "poss.dat.gehen.01", "{q}, und ich gehe zu ___ .", "mein", "B2", ["gesundheit", "familie"],
     K("Du gehst zu deinem Arzt", "Du gehst zu deiner Ärztin", "Du gehst zu deinem Kind", "Du gehst zu deinen Eltern"))
POSS("dat", "poss.dat.sitzen.01", "{q}, und ich sitze neben ___ .", "mein", "B2", ["arbeit_buero", "arbeit_meeting"],
     K("Du sitzt neben deinem Chef", "Du sitzt neben deiner Freundin", "Du sitzt neben deinem Kind", "Du sitzt neben deinen Kollegen"))

# ------------------------------------------------------------ demonstrative pronouns
DG, DT = fs.DG, fs.DT
def DEM(case, id_, text, cefr, doms, reg="neutral", **slots):
    fr(id_, text, DG(case), DT(case), cefr, doms, reg=reg, slots=slots)
# nominative
DEM("nom", "dem.nom.puenktlich.01", "{q} ___ {be} immer pünktlich.", "B1", ["arbeit_kunden", "arbeit_meeting"], q=K("Der Kunde? Ja,", "Die Kundin? Ja,", "Das Unternehmen? Ja,", "Die Kunden? Ja,"), be=BE)
DEM("nom", "dem.nom.kaputt.01", "{q} ___ {be} kaputt.", "B1", ["arbeit_it", "arbeit_buero"], q=K("Der Drucker? Ja,", "Die Kamera? Ja,", "Das Telefon? Ja,", "Die Lampen? Ja,"), be=BE)
DEM("nom", "dem.nom.morgen.01", "{q} ___ {be} morgen.", "B1", ["arbeit_meeting", "bildung"], q=K("Der Workshop? Ja,", "Die Schulung? Ja,", "Das Seminar? Ja,", "Die Treffen? Ja,"), be=BE)
DEM("nom", "dem.nom.unterschrieben.01", "{q} ___ {be} schon unterschrieben.", "B1", ["arbeit_recht", "arbeit_kunden"], q=K("Der Vertrag? Ja,", "Die Rechnung? Ja,", "Das Angebot? Ja,", "Die Unterlagen? Ja,"), be=BE)
DEM("nom", "dem.nom.kommen.01", "{q} ___ {v} erst morgen.", "B1", ["arbeit_team", "arbeit_bewerbung"], q=K("Der Praktikant? Nein,", "Die Praktikantin? Nein,", "Das Teammitglied? Nein,", "Die Praktikanten? Nein,"), v=VV("kommt", "kommen"))
DEM("nom", "dem.nom.lecker.01", "{q} ___ {be} sehr lecker.", "B1", ["essen", "arbeit_buero"], q=K("Der Salat? Ja,", "Die Suppe? Ja,", "Das Brot? Ja,", "Die Brötchen? Ja,"), be=BE)
DEM("nom", "dem.nom.fahren.01", "{q} ___ {v} heute nicht.", "B1", ["mobilitaet", "reisen"], q=K("Der Zug? Nein,", "Die Bahn? Nein,", "Das Taxi? Nein,", "Die Busse? Nein,"), v=VV("fährt", "fahren"))
DEM("nom", "dem.nom.geworden.01", "{q} ___ {be} gut geworden.", "B1", ["arbeit_projekt", "arbeit_feedback"], q=K("Der Bericht? Ja,", "Die Präsentation? Ja,", "Das Konzept? Ja,", "Die Ergebnisse? Ja,"), be=BE)
DEM("nom", "dem.nom.funktionieren.01", "{q} ___ {v} nicht.", "B1", ["arbeit_projekt", "arbeit_meeting"], q=K("Der Plan? Nein,", "Die Idee? Nein,", "Das Projekt? Nein,", "Die Ziele? Nein,"), v=VV("funktioniert", "funktionieren"))
# accusative
DEM("akk", "dem.akk.unterschreiben.01", "{q} ___ habe ich schon unterschrieben.", "B1", ["arbeit_recht", "behoerde"], q=K("Den Vertrag? Ja,", "Die Rechnung? Ja,", "Das Angebot? Ja,", "Die Unterlagen? Ja,"))
DEM("akk", "dem.akk.kennen.02", "{q} ___ kenne ich gut.", "B1", ["arbeit_team"], q=K("Den Kollegen? Ja,", "Die Kollegin? Ja,", "Das Teammitglied? Ja,", "Die Kollegen? Ja,"))
DEM("akk", "dem.akk.brauchen.01", "{q} ___ brauche ich nicht.", "B1", ["arbeit_it", "einkauf"], q=K("Den Laptop? Nein,", "Die Kamera? Nein,", "Das Handy? Nein,", "Die Kopfhörer? Nein,"))
DEM("akk", "dem.akk.essen.01", "{q} ___ nehme ich.", "B1", ["essen", "arbeit_buero"], q=K("Den Salat? Ja,", "Die Suppe? Ja,", "Das Brot? Ja,", "Die Brötchen? Ja,"))
DEM("akk", "dem.akk.lesen.01", "{q} ___ lese ich heute noch.", "B1", ["arbeit_projekt", "arbeit_feedback"], q=K("Den Bericht? Ja,", "Die Präsentation? Ja,", "Das Konzept? Ja,", "Die Ergebnisse? Ja,"))
DEM("akk", "dem.akk.absagen.01", "{q} ___ sage ich ab.", "B1", ["arbeit_meeting", "arbeit_kunden"], q=K("Den Termin? Nein,", "Die Sitzung? Nein,", "Das Gespräch? Nein,", "Die Besprechungen? Nein,"))
DEM("akk", "dem.akk.anrufen.01", "{q} ___ rufe ich gleich an.", "B1", ["arbeit_kunden", "arbeit_team"], q=K("Den Chef? Ja,", "Die Chefin? Ja,", "Das Team? Ja,", "Die Kunden? Ja,"))
DEM("akk", "dem.akk.nehmen.02", "{q} ___ nehmen wir morgen.", "B1", ["mobilitaet", "reisen"], q=K("Den Zug? Ja,", "Die Bahn? Ja,", "Das Auto? Ja,", "Die Busse? Ja,"))
DEM("akk", "dem.akk.gut.01", "{q} ___ finde ich gut.", "B1", ["arbeit_projekt", "arbeit_meeting"], q=K("Den Plan? Ja,", "Die Idee? Ja,", "Das Projekt? Ja,", "Die Ziele? Ja,"))
# dative
DEM("dat", "dem.dat.halten.01", "{q} Von ___ halte ich nichts.", "B2", ["arbeit_it", "arbeit_buero"], q=K("Der Drucker?", "Die Software?", "Das Telefon?", "Die Geräte?"))
DEM("dat", "dem.dat.bedanken.01", "{q} Bei ___ bedanke ich mich.", "B2", ["arbeit_team", "arbeit_feedback"], q=K("Der Kollege?", "Die Kollegin?", "Das Team?", "Die Kollegen?"))
DEM("dat", "dem.dat.gehen.01", "{q} Zu ___ gehe ich gleich.", "B2", ["arbeit_team", "familie", "alltag"], q=K("Der Chef?", "Die Chefin?", "Das Kind?", "Die Eltern?"))
DEM("dat", "dem.dat.zufrieden.01", "{q} Mit ___ bin ich zufrieden.", "B2", ["arbeit_projekt", "arbeit_meeting"], q=K("Der Vorschlag?", "Die Idee?", "Das Konzept?", "Die Pläne?"))
DEM("dat", "dem.dat.sitzen.01", "{q} Neben ___ sitze ich.", "B2", ["arbeit_kunden", "arbeit_meeting"], q=K("Der Kunde?", "Die Kundin?", "Das Unternehmen?", "Die Kunden?"))
DEM("dat", "dem.dat.teilnehmen.01", "{q} An ___ nehme ich teil.", "B2", ["bildung", "arbeit_meeting"], q=K("Der Kurs?", "Die Schulung?", "Das Seminar?", "Die Workshops?"))
DEM("dat", "dem.dat.arzt.01", "{q} Bei ___ war ich gestern.", "B2", ["gesundheit"], q=K("Der Arzt?", "Die Ärztin?", "Das Krankenhaus?", "Die Ärzte?"))
DEM("dat", "dem.dat.fahren.01", "{q} Mit ___ fahre ich nie.", "B2", ["mobilitaet", "reisen"], q=K("Der Zug?", "Die Bahn?", "Das Auto?", "Die Busse?"))
DEM("dat", "dem.dat.passen.01", "{q} Zu ___ passt der Käse.", "B2", ["essen", "alltag"], q=K("Der Salat?", "Die Suppe?", "Das Brot?", "Die Brötchen?"))
# genitive (demonstrative "dessen / deren" before a noun)
DEM("gen", "dem.gen.produkte.02", "{q} ___ Produkte.", "C1", ["handel", "arbeit_kunden"], reg="formal", q=K("Ich kenne den Hersteller und", "Ich kenne die Firma und", "Ich kenne das Unternehmen und", "Ich kenne die Hersteller und"))
DEM("gen", "dem.gen.familie.02", "{q} ___ Familie.", "C1", ["familie", "arbeit_team"], reg="formal", q=K("Wir besuchen den Kollegen und", "Wir besuchen die Kollegin und", "Wir besuchen das Teammitglied und", "Wir besuchen die Kollegen und"))
DEM("gen", "dem.gen.geduld.01", "{q} ___ Geduld.", "C1", ["arbeit_kunden", "arbeit_feedback"], reg="formal", q=K("Er lobt den Kunden und", "Er lobt die Kundin und", "Er lobt das Team und", "Er lobt die Kunden und"))
DEM("gen", "dem.gen.freunde.01", "{q} ___ Freunde.", "C1", ["familie", "freizeit"], reg="formal", q=K("Sie kennt den Chef und", "Sie kennt die Chefin und", "Sie kennt das Kind und", "Sie kennt die Eltern und"))
DEM("gen", "dem.gen.arbeit.01", "{q} ___ Arbeit.", "C1", ["arbeit_feedback", "arbeit_projekt"], reg="formal", q=K("Wir loben den Entwickler und", "Wir loben die Entwicklerin und", "Wir loben das Team und", "Wir loben die Entwickler und"))
DEM("gen", "dem.gen.nachbarn.01", "{q} ___ Kinder.", "C1", ["wohnen", "familie"], reg="formal", q=K("Ich schätze den Nachbarn und", "Ich schätze die Nachbarin und", "Ich schätze das Mädchen und", "Ich schätze die Nachbarn und"))
DEM("gen", "dem.gen.preise.01", "{q} ___ Preise.", "C1", ["handel", "arbeit_finanzen"], reg="formal", q=K("Sie erwähnt den Lieferanten und", "Sie erwähnt die Firma und", "Sie erwähnt das Unternehmen und", "Sie erwähnt die Lieferanten und"))
DEM("gen", "dem.gen.hilfe.01", "{q} ___ Hilfe.", "C1", ["gesundheit", "familie"], reg="formal", q=K("Er braucht den Arzt und", "Er braucht die Ärztin und", "Er braucht das Krankenhaus und", "Er braucht die Ärzte und"))
DEM("gen", "dem.gen.buero.01", "{q} ___ Büro.", "C1", ["arbeit_team", "arbeit_buero"], reg="formal", q=K("Sie fotografiert den Chef und", "Sie fotografiert die Chefin und", "Sie fotografiert das Team und", "Sie fotografiert die Chefs und"))

# ================================================================ round 3: more broad frames (RC frame targets, docs/data-formats.md 10.5)
# personal genitive
GENP("pron.gen.gedenken.01", "{pre} Die Stadt gedenkt ___ am Jahrestag.", T("verb", "gedenken", "gen"), "C1", ["gesellschaft", "kultur"])
GENP("pron.gen.beduerfen.02", "{pre} Das Projekt bedarf ___ dringend.", T("verb", "bedürfen", "gen"), "C1", ["arbeit_projekt", "arbeit_team"])
GENP("pron.gen.erfreuen.02", "{pre} Der Verein erfreut sich ___ seit Jahren.", T("verb", "sich_erfreuen", "gen"), "C1", ["gesellschaft", "freizeit"])
GENP("pron.gen.bedienen.02", "{pre} Die Firma bedient sich ___ bei Bedarf.", T("verb", "sich_bedienen", "gen"), "C1", ["arbeit_projekt", "arbeit_it"])
# reflexive
rf("refl.akk.freuen.ferien.01", "{s} ___ auf die Ferien.", "akk", "sich_freuen", "A2", ["familie", "reisen"],
   "Ich freue", "Du freust", {"3sg_m": "Der Junge freut", "3sg_f": "Die Schülerin freut", "3pl": "Die Kinder freuen"}, "Wir freuen", "Ihr freut")
rf("refl.akk.treffen.cafe.01", "{s} ___ am Samstag mit Freunden im Café.", "akk", "sich_treffen", "A2", ["freizeit", "alltag"],
   "Ich treffe", "Du triffst", {"3sg_m": "Der Kollege trifft", "3sg_f": "Die Kollegin trifft", "3pl": "Die Kollegen treffen"}, "Wir treffen", "Ihr trefft")
rf("refl.akk.anmelden.kurs.01", "{s} ___ für den Sprachkurs an.", "akk", "sich_anmelden", "A2", ["bildung", "arbeit_bewerbung"],
   "Ich melde", "Du meldest", {"3sg_m": "Der Student meldet", "3sg_f": "Die Studentin meldet", "3pl": "Die Studenten melden"}, "Wir melden", "Ihr meldet")
rf("refl.akk.kuemmern.kinder.01", "{s} ___ um die Kinder.", "akk", "sich_kümmern", "B1", ["familie", "alltag"],
   "Ich kümmere", "Du kümmerst", {"3sg_m": "Der Vater kümmert", "3sg_f": "Die Mutter kümmert", "3pl": "Die Eltern kümmern"}, "Wir kümmern", "Ihr kümmert")
rf("refl.akk.beschweren.service.01", "{s} ___ beim Service.", "akk", "sich_beschweren", "B1", ["arbeit_kunden", "einkauf"],
   "Ich beschwere", "Du beschwerst", {"3sg_m": "Der Kunde beschwert", "3sg_f": "Die Kundin beschwert", "3pl": "Die Kunden beschweren"}, "Wir beschweren", "Ihr beschwert")
rf("refl.dat.kaufen.tablet.01", "{s} ___ ein neues Tablet.", "dat", "sich_kaufen", "A2", ["einkauf", "tech"],
   "Ich kaufe", "Du kaufst", {"3sg_m": "Der Student kauft", "3sg_f": "Die Kollegin kauft", "3pl": "Die Kollegen kaufen"}, "Wir kaufen", "Ihr kauft")
rf("refl.dat.ansehen.film.01", "{s} ___ den Film am Abend an.", "dat", "sich_ansehen", "B1", ["kultur", "freizeit"],
   "Ich sehe", "Du siehst", {"3sg_m": "Der Kollege sieht", "3sg_f": "Die Freundin sieht", "3pl": "Die Kinder sehen"}, "Wir sehen", "Ihr seht")
rf("refl.dat.ueberlegen.schritt.01", "{s} ___ jeden Schritt genau.", "dat", "sich_überlegen", "B1", ["arbeit_projekt", "arbeit_meeting"],
   "Ich überlege", "Du überlegst", {"3sg_m": "Der Chef überlegt", "3sg_f": "Die Teamleiterin überlegt", "3pl": "Die Kollegen überlegen"}, "Wir überlegen", "Ihr überlegt")
rf("refl.dat.wuenschen.urlaub.01", "{s} ___ mehr Urlaub.", "dat", "sich_wünschen", "B1", ["arbeit_team", "reisen"],
   "Ich wünsche", "Du wünschst", {"3sg_m": "Der Kollege wünscht", "3sg_f": "Die Kollegin wünscht", "3pl": "Die Kollegen wünschen"}, "Wir wünschen", "Ihr wünscht")
rf("refl.dat.merken.namen.01", "{s} ___ jeden Namen sofort.", "dat", "sich_merken", "B1", ["arbeit_kunden", "bildung"],
   "Ich merke", "Du merkst", {"3sg_m": "Der Lehrer merkt", "3sg_f": "Die Lehrerin merkt", "3pl": "Die Lehrer merken"}, "Wir merken", "Ihr merkt")
# relative pronouns
P7_ = K("Der Techniker", "Die Technikerin", "Das Team", "Die Techniker")
REL("nom", "rel.nom.pruefen.01", "{ant}, ___ die Zahlen {cl}, {be} sehr genau.", "B1", ["arbeit_finanzen", "arbeit_team"], ant=P1, cl=VV("prüft", "prüfen"), be=BE)
REL("nom", "rel.nom.vorstellen.01", "{ant}, ___ das Projekt {cl}, {be} heute zum ersten Mal da.", "B1", ["arbeit_meeting", "arbeit_projekt"], ant=P6, cl=VV("vorstellt", "vorstellen"), be=BE)
REL("nom", "rel.nom.entwickeln.01", "{ant}, ___ die App {cl}, {be} seit Mai bei uns.", "B1", ["arbeit_it", "tech"], ant=P1, cl=VV("entwickelt", "entwickeln"), be=BE)
REL("nom", "rel.nom.schreiben.01", "{ant}, ___ den Newsletter {cl}, {be} im Homeoffice.", "B1", ["arbeit_homeoffice", "medien"], ant=P6, cl=VV("schreibt", "schreiben"), be=BE)
REL("nom", "rel.nom.zuhoeren.01", "{ant}, ___ gut {cl}, {be} bei allen beliebt.", "B1", ["arbeit_team", "arbeit_feedback"], ant=P1, cl=VV("zuhört", "zuhören"), be=BE)
REL("akk", "rel.akk.nutzen.01", "{ant}, ___ ich im Homeoffice nutze, {be} sehr schnell.", "B1", ["arbeit_homeoffice", "arbeit_it"], ant=D1, be=BE)
REL("akk", "rel.akk.loben.01", "{ant}, ___ wir letzte Woche gelobt haben, {be} jetzt befördert.", "B1", ["arbeit_feedback", "arbeit_team"], ant=P6, be=BE)
REL("akk", "rel.akk.messe.01", "{ant}, ___ ich auf der Messe kennengelernt habe, {be} aus Leipzig.", "B1", ["arbeit_kunden", "handel"], ant=P2, be=BE)
REL("akk", "rel.akk.kundenlob.01", "{ant}, ___ die Kunden oft loben, {be} bei uns beliebt.", "B1", ["arbeit_kunden", "arbeit_feedback"], ant=P1, be=BE)
REL("akk", "rel.akk.buchtipp.01", "{ant}, ___ ich dir empfohlen habe, {be} wirklich gut.", "B1", ["medien", "bildung", "freizeit"], ant=A1_, be=BE)
REL("dat", "rel.dat.helfen.01", "{ant}, ___ ich oft helfe, {be} sehr dankbar.", "B1", ["arbeit_team", "alltag"], ant=P1, be=BE)
REL("dat", "rel.dat.angebot.01", "{ant}, ___ ich das Angebot geschickt habe, {v} noch nicht.", "B1", ["arbeit_kunden", "handel"], ant=P2, v=VV("antwortet", "antworten"))
REL("dat", "rel.dat.gefallen.02", "{ant}, ___ die Arbeit gut gefällt, {v} gern bei uns.", "B1", ["arbeit_team", "arbeit_feedback"], ant=P6, v=VV("bleibt", "bleiben"))
REL("dat", "rel.dat.erklaeren.01", "{ant}, ___ wir den Zugang erklärt haben, {v} jetzt allein.", "B1", ["arbeit_it", "arbeit_team"], ant=P3, v=VV("arbeitet", "arbeiten"))
REL("dat", "rel.dat.vertrauen.01", "{ant}, ___ das Team vertraut, {be} sehr zuverlässig.", "B1", ["arbeit_team", "arbeit_feedback"], ant=P1, be=BE)
REL("gen", "rel.gen.vorschlag.01", "{ant}, ___ Vorschlag wir angenommen haben, {be} neu im Team.", "B2", ["arbeit_projekt", "arbeit_meeting"], ant=P1, be=BE)
REL("gen", "rel.gen.stelle.01", "{ant}, ___ Stelle ausgeschrieben ist, {v} uns bald.", "B2", ["arbeit_bewerbung", "arbeit_team"], ant=P1, v=VV("verlässt", "verlassen"))
REL("gen", "rel.gen.rechnung.01", "{ant}, ___ Rechnung noch offen ist, {v} heute an.", "B2", ["arbeit_kunden", "arbeit_finanzen"], ant=P2, v=VV("ruft", "rufen"))
REL("gen", "rel.gen.projekt.01", "{ant}, ___ Projekt gestern gestartet ist, {be} sehr motiviert.", "B2", ["arbeit_projekt", "arbeit_team"], ant=P6, be=BE)
REL("gen", "rel.gen.daten.01", "{ant}, ___ Daten wir speichern, {be} damit einverstanden.", "B2", ["arbeit_recht", "arbeit_kunden"], ant=P2, be=BE)
# possessive pronouns
POSS("nom", "poss.nom.auto.01", "{q} – Nein, ___ {be} im Auto.", "mein", "A2", ["alltag", "mobilitaet"],
     K("Ist das dein Koffer?", "Ist das deine Jacke?", "Ist das dein Fahrrad?", "Sind das deine Schuhe?"), be=K("liegt", "liegt", "liegt", "liegen"))
POSS("nom", "poss.nom.reinigung.01", "{q} – Nein, ___ {be} noch in der Reinigung.", "mein", "B1", ["alltag", "einkauf"],
     K("Ist das dein Mantel?", "Ist das deine Jacke?", "Ist das dein Kleid?", "Sind das deine Hosen?"), be=BE)
POSS("nom", "poss.nom.plastik.01", "{q} – Nein, ___ {be} aus Metall.", "mein", "B1", ["umwelt", "alltag"],
     K("Ist das dein Becher?", "Ist das deine Flasche?", "Ist das dein Glas?", "Sind das deine Tassen?"), be=BE)
POSS("nom", "poss.nom.karte.01", "{q} – Nein, ___ {be} noch gültig.", "mein", "A2", ["reisen", "behoerde"],
     K("Ist das dein Ausweis?", "Ist das deine Karte?", "Ist das dein Ticket?", "Sind das deine Tickets?"), be=BE)
POSS("nom", "poss.nom.laenger.01", "{q} – Nein, ___ {be} viel länger.", "mein", "B1", ["reisen", "bildung"],
     K("Ist das dein Weg?", "Ist das deine Reise?", "Ist das dein Studium?", "Sind das deine Wege?"), be=BE)
POSS("akk", "poss.akk.weg.01", "{q} Ich brauche ___ morgen.", "dein", "B1", ["alltag", "arbeit_buero"],
     K("Mein Schlüssel ist weg.", "Meine Karte ist weg.", "Mein Handy ist weg.", "Meine Schlüssel sind weg."))
POSS("akk", "poss.akk.leihen.02", "{q} Ich leihe dir gern ___ .", "mein", "B1", ["arbeit_buero", "bildung"],
     K("Du hast keinen Stift.", "Du hast keine Brille.", "Du hast kein Ladekabel.", "Du hast keine Kopfhörer."))
POSS("akk", "poss.akk.zeigen.02", "{q} Ich zeige dir ___ später.", "mein", "B1", ["arbeit_projekt", "arbeit_meeting"],
     K("Hier ist dein Entwurf.", "Hier ist deine Idee.", "Hier ist dein Konzept.", "Hier sind deine Entwürfe."))
POSS("akk", "poss.akk.mitbringen.01", "{q} Ich bringe ___ morgen mit.", "dein", "B1", ["alltag", "familie"],
     K("Du hast deinen Ball vergessen.", "Du hast deine Mütze vergessen.", "Du hast dein Buch vergessen.", "Du hast deine Handschuhe vergessen."))
POSS("akk", "poss.akk.verkaufen.01", "{q} Ich verkaufe ___ nicht.", "mein", "B1", ["einkauf", "alltag"],
     K("Du willst meinen Computer kaufen.", "Du willst meine Kamera kaufen.", "Du willst mein Auto kaufen.", "Du willst meine Bücher kaufen."))
POSS("dat", "poss.dat.arbeiten.02", "{q}, und ich arbeite mit ___ .", "mein", "B2", ["arbeit_it", "arbeit_buero"],
     K("Du arbeitest mit deinem Laptop", "Du arbeitest mit deiner Kamera", "Du arbeitest mit deinem Tablet", "Du arbeitest mit deinen Ordnern"))
POSS("dat", "poss.dat.vertrauen.01", "{q}, und ich vertraue ___ .", "mein", "B2", ["arbeit_team", "arbeit_feedback"],
     K("Du vertraust deinem Chef", "Du vertraust deiner Chefin", "Du vertraust deinem Team", "Du vertraust deinen Kollegen"))
POSS("dat", "poss.dat.antworten.01", "{q}, und ich antworte ___ .", "mein", "B2", ["arbeit_kunden", "arbeit_homeoffice"],
     K("Du antwortest deinem Kunden", "Du antwortest deiner Kundin", "Du antwortest deinem Kind", "Du antwortest deinen Kunden"))
POSS("dat", "poss.dat.spielen.01", "{q}, und ich spiele mit ___ .", "mein", "B2", ["familie", "freizeit"],
     K("Du spielst mit deinem Sohn", "Du spielst mit deiner Tochter", "Du spielst mit deinem Kind", "Du spielst mit deinen Kindern"))
POSS("dat", "poss.dat.gratulieren.01", "{q}, und ich gratuliere ___ .", "mein", "B2", ["arbeit_team", "familie"],
     K("Du gratulierst deinem Kollegen", "Du gratulierst deiner Kollegin", "Du gratulierst deinem Team", "Du gratulierst deinen Eltern"))
# demonstrative pronouns
DEM("nom", "dem.nom.ausgebucht.01", "{q} ___ {be} leider ausgebucht.", "B1", ["reisen", "bildung"], q=K("Der Kurs? Ja,", "Die Reise? Ja,", "Das Hotel? Ja,", "Die Zimmer? Ja,"), be=BE)
DEM("nom", "dem.nom.teuer.01", "{q} ___ {be} nicht billig.", "B1", ["einkauf", "arbeit_it"], q=K("Der Laptop? Nein,", "Die Software? Nein,", "Das Handy? Nein,", "Die Geräte? Nein,"), be=BE)
DEM("nom", "dem.nom.anrufen.01", "{q} ___ {v} gleich an.", "B1", ["arbeit_kunden", "arbeit_team"], q=K("Der Kunde? Ja,", "Die Kundin? Ja,", "Das Büro? Ja,", "Die Kunden? Ja,"), v=VV("ruft", "rufen"))
DEM("nom", "dem.nom.arbeiten.01", "{q} ___ {v} schon seit Jahren hier.", "B1", ["arbeit_team", "arbeit_it"], q=K("Der Techniker? Ja,", "Die Technikerin? Ja,", "Das Team? Ja,", "Die Techniker? Ja,"), v=VV("arbeitet", "arbeiten"))
DEM("nom", "dem.nom.umsonst.01", "{q} ___ {be} umsonst.", "B1", ["essen", "arbeit_buero"], q=K("Der Kaffee? Ja,", "Die Brezel? Ja,", "Das Wasser? Ja,", "Die Getränke? Ja,"), be=BE)
DEM("akk", "dem.akk.benutzen.01", "{q} ___ benutze ich nie.", "B1", ["arbeit_buero", "alltag"], q=K("Den Aufzug? Nein,", "Die Treppe? Nein,", "Das Fahrrad? Nein,", "Die Parkplätze? Nein,"))
DEM("akk", "dem.akk.einladen.01", "{q} ___ lade ich ein.", "B1", ["wohnen", "freizeit"], q=K("Den Nachbarn? Ja,", "Die Nachbarin? Ja,", "Das Mädchen? Ja,", "Die Nachbarn? Ja,"))
DEM("akk", "dem.akk.kaufen.01", "{q} ___ kaufe ich nicht.", "B1", ["einkauf"], q=K("Den Mantel? Nein,", "Die Jacke? Nein,", "Das Hemd? Nein,", "Die Schuhe? Nein,"))
DEM("akk", "dem.akk.bezahlen.01", "{q} ___ habe ich schon bezahlt.", "B1", ["reisen", "geld"], q=K("Den Kurs? Ja,", "Die Miete? Ja,", "Das Hotel? Ja,", "Die Tickets? Ja,"))
DEM("akk", "dem.akk.sehen.02", "{q} ___ sehe ich morgen.", "B1", ["gesundheit", "familie"], q=K("Den Arzt? Ja,", "Die Ärztin? Ja,", "Das Kind? Ja,", "Die Eltern? Ja,"))
DEM("dat", "dem.dat.gehoert.01", "{q} Von ___ habe ich viel gehört.", "B2", ["arbeit_meeting", "bildung"], q=K("Der Trainer?", "Die Trainerin?", "Das Konzept?", "Die Neuerungen?"))
DEM("dat", "dem.dat.problem.01", "{q} Mit ___ habe ich ein Problem.", "B2", ["arbeit_it", "arbeit_team"], q=K("Der Chef?", "Die Software?", "Das Gerät?", "Die Kollegen?"))
DEM("dat", "dem.dat.fragen.01", "{q} Nach ___ fragt jeder.", "B2", ["arbeit_finanzen", "arbeit_meeting"], q=K("Der Termin?", "Die Rechnung?", "Das Ergebnis?", "Die Unterlagen?"))
DEM("dat", "dem.dat.schlau.01", "{q} Aus ___ werde ich nicht schlau.", "B2", ["arbeit_projekt", "arbeit_it"], q=K("Der Plan?", "Die Anleitung?", "Das Dokument?", "Die Zahlen?"))
DEM("dat", "dem.dat.kaufen.01", "{q} Bei ___ kaufe ich nie.", "B2", ["einkauf", "handel"], q=K("Der Händler?", "Die Firma?", "Das Geschäft?", "Die Händler?"))
DEM("gen", "dem.gen.folgen.01", "{q} ___ Folgen.", "C1", ["arbeit_projekt", "arbeit_meeting"], reg="formal", q=K("Wir diskutieren den Vorschlag und", "Wir diskutieren die Idee und", "Wir diskutieren das Konzept und", "Wir diskutieren die Pläne und"))
DEM("gen", "dem.gen.qualitaet.01", "{q} ___ Qualität.", "C1", ["tech", "einkauf"], reg="formal", q=K("Wir testen den Akku und", "Wir testen die Kamera und", "Wir testen das Display und", "Wir testen die Geräte und"))
DEM("gen", "dem.gen.ergebnis.01", "{q} ___ Ergebnis.", "C1", ["arbeit_projekt", "bildung"], reg="formal", q=K("Sie analysiert den Test und", "Sie analysiert die Umfrage und", "Sie analysiert das Experiment und", "Sie analysiert die Tests und"))
DEM("gen", "dem.gen.kosten.01", "{q} ___ Kosten.", "C1", ["arbeit_finanzen", "arbeit_recht"], reg="formal", q=K("Sie prüft den Vertrag und", "Sie prüft die Rechnung und", "Sie prüft das Angebot und", "Sie prüft die Verträge und"))
DEM("gen", "dem.gen.namen.01", "{q} ___ Namen.", "C1", ["medien", "kultur"], reg="formal", q=K("Ich kenne den Autor und", "Ich kenne die Autorin und", "Ich kenne das Kind und", "Ich kenne die Autoren und"))
rf("refl.dat.notieren.idee.01", "{s} ___ jede Idee sofort.", "dat", "sich_notieren", "B1", ["arbeit_meeting", "bildung"],
   "Ich notiere", "Du notierst", {"3sg_m": "Der Student notiert", "3sg_f": "Die Studentin notiert", "3pl": "Die Studenten notieren"}, "Wir notieren", "Ihr notiert")
rf("refl.dat.kaufen.sofa.01", "{s} ___ ein neues Sofa.", "dat", "sich_kaufen", "B1", ["wohnen", "einkauf"],
   "Ich kaufe", "Du kaufst", {"3sg_m": "Der Nachbar kauft", "3sg_f": "Die Nachbarin kauft", "3pl": "Die Nachbarn kaufen"}, "Wir kaufen", "Ihr kauft")
rf("refl.akk.erholen.urlaub.01", "{s} ___ im Urlaub gut.", "akk", "sich_entspannen", "B1", ["reisen", "gesundheit"],
   "Ich entspanne", "Du entspannst", {"3sg_m": "Der Chef entspannt", "3sg_f": "Die Ärztin entspannt", "3pl": "Die Kinder entspannen"}, "Wir entspannen", "Ihr entspannt")
rf("refl.akk.bewerben.entwickler.01", "{s} ___ um eine Stelle als Entwickler.", "akk", "sich_bewerben", "B1", ["arbeit_bewerbung"],
   "Ich bewerbe", "Du bewirbst", {"3sg_m": "Der Student bewirbt", "3sg_f": "Die Studentin bewirbt", "3pl": "Die Studenten bewerben"}, "Wir bewerben", "Ihr bewerbt")
rf("refl.akk.beeilen.zug.01", "{s} ___ , der Zug fährt gleich.", "akk", "sich_beeilen", "A2", ["mobilitaet", "alltag"],
   "Ich beeile", "Du beeilst", {"3sg_m": "Der Kollege beeilt", "3sg_f": "Die Kollegin beeilt", "3pl": "Die Kollegen beeilen"}, "Wir beeilen", "Ihr beeilt")
rf("refl.akk.treffen.montag.01", "{s} ___ jeden Montag mit Freunden zum Sport.", "akk", "sich_treffen", "A2", ["freizeit", "gesundheit"],
   "Ich treffe", "Du triffst", {"3sg_m": "Der Nachbar trifft", "3sg_f": "Die Nachbarin trifft", "3pl": "Die Nachbarn treffen"}, "Wir treffen", "Ihr trefft")
rf("refl.akk.entscheiden.hotel.01", "{s} ___ für das günstige Hotel.", "akk", "sich_entscheiden", "B1", ["reisen", "geld"],
   "Ich entscheide", "Du entscheidest", {"3sg_m": "Der Gast entscheidet", "3sg_f": "Die Kundin entscheidet", "3pl": "Die Gäste entscheiden"}, "Wir entscheiden", "Ihr entscheidet")
rf("refl.dat.holen.tee.01", "{s} ___ noch einen Tee.", "dat", "sich_holen", "A1", ["essen", "arbeit_buero"],
   "Ich hole", "Du holst", {"3sg_m": "Der Gast holt", "3sg_f": "Die Kollegin holt", "3pl": "Die Gäste holen"}, "Wir holen", "Ihr holt", trig=RSD("sich_holen"))
rf("refl.dat.kaufen.jacke.01", "{s} ___ eine warme Jacke.", "dat", "sich_kaufen", "A2", ["einkauf", "alltag"],
   "Ich kaufe", "Du kaufst", {"3sg_m": "Der Junge kauft", "3sg_f": "Die Schwester kauft", "3pl": "Die Kinder kaufen"}, "Wir kaufen", "Ihr kauft")
rf("refl.dat.ansehen.stadt.01", "{s} ___ die Stadt am Wochenende an.", "dat", "sich_ansehen", "B1", ["reisen", "freizeit"],
   "Ich sehe", "Du siehst", {"3sg_m": "Der Gast sieht", "3sg_f": "Die Touristin sieht", "3pl": "Die Touristen sehen"}, "Wir sehen", "Ihr seht")
rf("refl.dat.vorstellen.reise.01", "{s} ___ die Reise ganz anders vor.", "dat", "sich_vorstellen", "B1", ["reisen", "familie"],
   "Ich stelle", "Du stellst", {"3sg_m": "Der Vater stellt", "3sg_f": "Die Mutter stellt", "3pl": "Die Eltern stellen"}, "Wir stellen", "Ihr stellt")
# personal dative / accusative: additional contexts
DAT("pron.dat.gehoeren.schluessel.01", "{pre} Der Schlüssel gehört ___ .", "gehören", "A2", ["alltag", "arbeit_buero"], ALL9)
DAT("pron.dat.folgen.weg.01", "{pre} Im Wald folgt der Hund ___ .", "folgen", "A2", ["freizeit", "natur"], ALL9)
DAT("pron.dat.passen.jacke.01", "{pre} Die Jacke passt ___ sehr gut.", "passen", "A2", ["einkauf", "alltag"], ALL9)
DAT("pron.dat.fehlen.zeit.01", "{pre} Im Moment fehlt ___ die Zeit.", "fehlen", "A2", ["arbeit_projekt", "alltag"], ALL9)
DAT("pron.dat.verkaufen.auto.01", "{pre} Der Händler verkauft ___ das Auto günstig.", "verkaufen", "A2", ["mobilitaet", "einkauf"], ALL9)
DAT("pron.dat.erzaehlen.reise.01", "{pre} Die Nachbarin erzählt ___ von der Reise.", "erzählen", "A2", ["reisen", "wohnen"], ALL9)
ACC("pron.akk.mitnehmen.auto.01", "{pre} Der Nachbar nimmt ___ im Auto mit.", "mitnehmen", "A2", ["mobilitaet", "wohnen"], ALL9, trig=T("construction", "mitnehmen", "akk", "Bei „mitnehmen“ steht das Objekt im Akkusativ."))
ACC("pron.akk.hoeren.radio.01", "{pre} Im Radio hört man ___ oft.", "hören", "A1", ["freizeit", "alltag"], ALL9)
ACC("pron.akk.mogen.klasse.01", "{pre} Alle in der Klasse mögen ___ .", "mögen", "A1", ["bildung", "alltag"], ALL9)
# round 3b: B2 dative relatives, B1/B2 nominative possessives, further accusative personal frames
REL("dat", "rel.dat.zustimmen.01", "{ant}, ___ wir zugestimmt haben, {be} jetzt im Team.", "B2", ["arbeit_team", "arbeit_projekt"], ant=P1, be=BE)
REL("dat", "rel.dat.widersprechen.01", "{ant}, ___ niemand widerspricht, {v} die Sitzung.", "B2", ["arbeit_meeting", "arbeit_team"], ant=P6, v=VV("leitet", "leiten"))
REL("dat", "rel.dat.begegnen.01", "{ant}, ___ wir im Flur begegnet sind, {be} neu im Haus.", "B2", ["arbeit_buero", "wohnen"], ant=P1, be=BE)
REL("dat", "rel.dat.danken.01", "{ant}, ___ wir herzlich danken, {v} nächste Woche in Rente.", "B2", ["arbeit_team", "arbeit_feedback"], ant=P6, v=VV("geht", "gehen"))
REL("dat", "rel.dat.vertrauen.02", "{ant}, ___ die Kunden vertrauen, {be} schon lange im Geschäft.", "B2", ["arbeit_kunden", "handel"], ant=P2, be=BE)
REL("dat", "rel.dat.raten.01", "{ant}, ___ ich zur Vorsicht rate, {be} noch unerfahren.", "B2", ["arbeit_team", "arbeit_finanzen"], ant=P3, be=BE)
POSS("nom", "poss.nom.bericht.02", "{q} – Nein, ___ {be} noch in Arbeit.", "mein", "B1", ["arbeit_projekt", "arbeit_homeoffice"],
     K("Ist das dein Vertrag?", "Ist das deine Rechnung?", "Ist das dein Angebot?", "Sind das deine Entwürfe?"), be=BE)
POSS("nom", "poss.nom.pause.01", "{q} – Nein, ___ {be} erst um drei.", "mein", "B1", ["arbeit_buero", "arbeit_meeting"],
     K("Ist das dein Termin?", "Ist das deine Pause?", "Ist das dein Meeting?", "Sind das deine Termine?"), be=BE)
POSS("nom", "poss.nom.platz.01", "{q} – Nein, ___ {be} dort hinten.", "mein", "B1", ["arbeit_buero", "reisen"],
     K("Ist das dein Platz?", "Ist das deine Bank?", "Ist das dein Zimmer?", "Sind das deine Plätze?"), be=BE)
POSS("nom", "poss.nom.firma.01", "{q} – Nein, ___ {be} viel größer.", "mein", "B1", ["arbeit_buero", "arbeit_team"],
     K("Ist das dein Chef?", "Ist das deine Firma?", "Ist das dein Büro?", "Sind das deine Kollegen?"), be=BE)
POSS("nom", "poss.nom.backup.01", "{q} – Nein, ___ {be} auf dem Server.", "mein", "B1", ["arbeit_it", "tech"],
     K("Ist das dein Ordner?", "Ist das deine Datei?", "Ist das dein Dokument?", "Sind das deine Dateien?"), be=BE)
POSS("nom", "poss.nom.gruen.01", "{q} – Nein, ___ {be} schon fertig.", "mein", "B2", ["arbeit_projekt", "arbeit_feedback"],
     K("Ist das dein Bericht?", "Ist das deine Zusammenfassung?", "Ist das dein Konzept?", "Sind das deine Notizen?"), be=BE)
ACC("pron.akk.einstellen.b1.01", "{pre} Das Unternehmen stellt ___ im Herbst fest an.", "einstellen", "B1", ["arbeit_bewerbung", "arbeit_team"], ALL9)
ACC("pron.akk.ueberzeugen.01", "{pre} Das Angebot überzeugt ___ sofort.", "überzeugen", "B1", ["arbeit_kunden", "einkauf"], ALL9)
ACC("pron.akk.informieren.b1.01", "{pre} Die Abteilung informiert ___ rechtzeitig über die Änderung.", "informieren", "B1", ["arbeit_team", "behoerde"], ALL9)
ACC("pron.akk.abholen.01", "{pre} Die Nachbarin holt ___ vom Bahnhof ab.", "abholen", "A2", ["mobilitaet", "wohnen"], ALL9, trig=T("construction", "abholen", "akk", "Bei „abholen“ steht das Objekt im Akkusativ."))
REL("dat", "rel.dat.folgen.01", "{ant}, ___ wir seit Jahren folgen, {be} immer noch aktiv.", "B2", ["medien", "arbeit_kunden"], ant=P1, be=BE)
REL("dat", "rel.dat.gehoeren.01", "{ant}, ___ das Büro gehört, {v} heute nicht im Haus.", "B2", ["arbeit_buero", "arbeit_team"], ant=P2, v=VV("ist", "sind"))
REL("dat", "rel.dat.schaden.01", "{ant}, ___ der Skandal geschadet hat, {v} jetzt vorsichtiger.", "B2", ["arbeit_kunden", "gesellschaft"], ant=P2, v=VV("handelt", "handeln"))
REL("dat", "rel.dat.imponieren.01", "{ant}, ___ der Vortrag imponiert hat, {v} sofort ein Angebot.", "B2", ["arbeit_meeting", "arbeit_kunden"], ant=P2, v=VV("macht", "machen"))
REL("dat", "rel.dat.abhelfen.01", "{ant}, ___ wir beim Umzug geholfen haben, {be} sehr dankbar.", "B2", ["wohnen", "alltag"], ant=P1, be=BE)
REL("dat", "rel.dat.verbieten.01", "{ant}, ___ der Arzt Kaffee verboten hat, {v} jetzt Tee.", "B2", ["gesundheit", "essen"], ant=P1, v=VV("trinkt", "trinken"))
REL("dat", "rel.dat.auffallen.01", "{ant}, ___ der Fehler aufgefallen ist, {v} sofort Bescheid.", "B2", ["arbeit_it", "arbeit_team"], ant=P6, v=VV("gibt", "geben"))

