"""Real-life frames (owner feedback 2026-10): family, friends, party, travel mishaps, boredom, feelings, neighbours, Berlin, Koeln, regions, social media.
Same machinery as frames_np.std()/mass(): number-forced NP frames with a keyed `tail` slot (antecedent) for akk/dat/gen and a written-in verb for nom.
Differences to the work-centred frames:
  * tails come from LIFE_BANK (below), tagged pos / neg / any so that "denn sie ist oft schlecht gelaunt" never follows "wir besuchen die Tante";
  * the pool may contain any lexicon noun (frames_np.MODE["life"] = True);
  * register is mostly `informal` (colloquial but standard German spelling, see data/grammar/regional.yaml).
"""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import frames_np as fn
from frames_np import TV, CX, SUBJ, GENATTR_, TT, NOUNS, inject, sg_ok, plural_ok, emit

PRS = {"person", "role"}
THG = {"device", "object", "vehicle", "software"}
FEL = {"feeling", "conflict"}
# (cefr, text before the verb, verb sg, verb pl, allowed sem classes, tone)    tone: pos | neg | any
LIFE_BANK = [
 # persons
 ("A1", "sehr nett", "ist", "sind", PRS, "pos"), ("A1", "sehr lustig", "ist", "sind", PRS, "pos"), ("A1", "morgen Zeit", "hat", "haben", PRS, "pos"),
 ("A1", "heute müde", "ist", "sind", PRS, "any"),
 ("A1", "heute sauer", "ist", "sind", PRS, "neg"), ("A1", "ein bisschen traurig", "ist", "sind", PRS, "neg"), ("A1", "oft laut", "ist", "sind", PRS, "neg"),
 ("A2", "immer für uns da", "ist", "sind", PRS, "pos"), ("A2", "ziemlich witzig", "ist", "sind", PRS, "pos"), ("A2", "oft gut gelaunt", "ist", "sind", PRS, "pos"),
 ("A2", "manchmal ziemlich stur", "ist", "sind", PRS, "neg"), ("A2", "oft schlecht gelaunt", "ist", "sind", PRS, "neg"),
 ("A2", "heute wieder genervt", "ist", "sind", PRS, "neg"), ("A2", "oft zu spät", "kommt", "kommen", PRS, "neg"),
 ("B1", "gerade ziemlich gestresst", "ist", "sind", PRS, "any"), ("B1", "manchmal ganz schön anstrengend", "ist", "sind", PRS, "neg"),
 ("B1", "oft sehr direkt", "ist", "sind", PRS, "any"),
 # events
 ("A1", "sehr lustig", "ist", "sind", {"event"}, "pos"), ("A1", "heute Abend", "ist", "sind", {"event"}, "any"), ("A1", "nicht teuer", "ist", "sind", {"event"}, "any"),
 ("A2", "schon lange geplant", "ist", "sind", {"event"}, "any"), ("A2", "echt schön", "ist", "sind", {"event"}, "pos"), ("A2", "bald vorbei", "ist", "sind", {"event", "feeling", "conflict"}, "any"),
 ("A2", "ziemlich anstrengend", "ist", "sind", {"event", "feeling", "conflict"}, "neg"), ("A2", "oft ziemlich chaotisch", "ist", "sind", {"event"}, "neg"),
 ("B1", "immer ein Highlight", "ist", "sind", {"event"}, "pos"), ("B1", "gar nicht so schlimm", "ist", "sind", {"event", "conflict", "feeling"}, "neg"),
 # places
 ("A1", "sehr schön", "ist", "sind", {"place", "nature"}, "pos"), ("A1", "immer voll", "ist", "sind", {"place"}, "any"), ("A1", "nicht weit von hier", "ist", "sind", {"place"}, "any"),
 ("A1", "sehr laut", "ist", "sind", {"place"}, "neg"), ("A2", "sehr gemütlich", "ist", "sind", {"place"}, "pos"), ("A2", "leider geschlossen", "ist", "sind", {"place"}, "neg"),
 ("A2", "oft zu voll", "ist", "sind", {"place"}, "neg"), ("B1", "bei uns um die Ecke", "ist", "sind", {"place"}, "pos"), ("B1", "ziemlich bekannt", "ist", "sind", {"place"}, "any"),
 # things, devices, vehicles
 ("A1", "nicht teuer", "ist", "sind", THG | {"food"}, "any"), ("A1", "schon kaputt", "ist", "sind", THG, "neg"), ("A1", "sehr praktisch", "ist", "sind", THG, "pos"),
 ("A2", "viel zu laut", "ist", "sind", {"device", "vehicle"}, "neg"), 
 ("A2", "heute leider zu spät", "kommt", "kommen", {"vehicle"}, "neg"),
 ("B1", "leider wieder defekt", "ist", "sind", {"device", "vehicle"}, "neg"), ("B1", "gerade im Angebot", "ist", "sind", THG | {"food"}, "pos"),
 # objects of leisure
 ("A1", "sehr spannend", "ist", "sind", {"document", "event", "object"}, "pos"), ("A2", "ziemlich langweilig", "ist", "sind", {"document", "event", "object"}, "neg"),
 ("A2", "echt witzig", "ist", "sind", {"document", "message", "event"}, "pos"), ("A2", "ziemlich lang", "ist", "sind", {"document", "message", "event"}, "neg"),
 # food
 ("A1", "sehr lecker", "ist", "sind", {"food"}, "pos"), ("A2", "leider schon aus", "ist", "sind", {"food"}, "neg"), ("A2", "oft zu süß", "ist", "sind", {"food"}, "neg"),
 ("B1", "bei uns sehr beliebt", "ist", "sind", {"food"}, "pos"),
 # messages, documents
 ("A2", "nicht schlimm", "ist", "sind", {"conflict"}, "any"),
 ("B1", "leider noch offen", "ist", "sind", {"message", "document", "conflict"}, "neg"),
 # feelings, conflicts, abstract
 ("A2", "echt schlimm", "ist", "sind", {"feeling", "conflict"}, "neg"),
 ("B1", "kaum zu ertragen", "ist", "sind", {"feeling", "conflict"}, "neg"),
 ("B1", "immer größer", "wird", "werden", {"feeling", "conflict", "abstract"}, "neg"),
 ("A2", "oft nervig", "ist", "sind", {"abstract", "conflict"}, "neg"),
 # time
 ("A2", "bald da", "ist", "sind", {"time", "event"}, "any"), ("B1", "heute besonders lang", "ist", "sind", {"time"}, "neg"),
]
GENERIC_LIFE = {"sehr gut", "für uns wichtig", "uns bekannt"}

# pools -----------------------------------------------------------------------------------------------------------------------------------------------
FAM = "Mutter Vater Mama Papa Oma Opa Onkel Tante Bruder Schwester Cousin Cousine Großmutter Großvater Neffe Nichte Sohn Tochter Enkel"
FRI = "Freund Freundin Schulfreund Schulfreundin Mitbewohner Mitbewohnerin Nachbar Nachbarin Cousin Cousine Kollege Kollegin"
KIDS = "Kind Teenager Sohn Tochter Bruder Schwester Neffe Nichte Junge Mädchen Enkel"
NERV = "Nervensäge Spielverderber Besserwisser Angeber Dickkopf Teenager Nachbar Nachbarin Bruder Schwester Kind Cousin"
GUEST = "Gast Gastgeber Gastgeberin Freund Freundin Nachbar Nachbarin Cousin Cousine Onkel Tante Geburtstagskind Schulfreund Schulfreundin"
NEIGH = "Nachbar Nachbarin Mitbewohner Mitbewohnerin Vermieter Vermieterin Hausmeister Mieter Mieterin"
TOUR = "Tourist Touristin Reiseleiter Reiseleiterin Berliner Berlinerin Kölner Kölnerin Fan Gast"
HOUSEDEV = "Fernseher Radio Staubsauger Waschmaschine Spülmaschine Musikanlage Lautsprecher Wecker Klingel Bohrmaschine Heizung"
GAMES = "Computerspiel Videospiel Handyspiel Puzzle Kartenspiel Brettspiel Hörbuch Krimi Buch Serie Film Roman Podcast"
PARTYEV = "Party Fete Familienfeier Hochzeit Feier Überraschung Grillabend Spieleabend Stammtisch Kneipentour Konzert Festival"
NIGHT = "Kneipe Bar Club Disco Stammkneipe Biergarten Kiezkneipe Brauhaus Imbiss Imbissbude Café Restaurant"
TRAVELP = "Hotel Campingplatz Raststätte Bahnhof Flughafen Hotelzimmer Ferienwohnung Unterkunft Strand Freizeitpark"
VEHIC = "Zug Bus S-Bahn Nachtbus Taxi Fähre Schiff Mietwagen Wohnmobil Auto Straßenbahn U-Bahn Abschleppwagen"
TRIPEV = "Städtetrip Trip Zugfahrt Autofahrt Rundreise Reise Ausflug Spaziergang Flug Wanderung Radtour Familienausflug"
FOODP = "Torte Geburtstagstorte Currywurst Döner Brezel Wurst Limonade Cocktail Stulle Kuchen Brötchen Salat Suppe Pizza"
FOODB = "Currywurst Boulette Schrippe Döner Stulle Bemme Fischbrötchen Brezel Weißwurst Torte Wurst"
BERLINP = "Kiez Späti Fernsehturm Hauptstadt Kiezkneipe Flohmarkt Biergarten Imbiss Park Bahnhof"
KOELNP = "Dom Veedel Büdchen Brauhaus Rheinufer Altstadt Karnevalsverein Weihnachtsmarkt Biergarten Café"
REGP = "Zeche Hafen Dorf Region Stadion Brauhaus Biergarten Altstadt Oktoberfest Weihnachtsmarkt Stadt"
SOCDOC = "Selfie Profil Emoji Meme Screenshot Playlist Foto Video Podcast Hörbuch Beitrag"
SOCMSG = "Nachricht Sprachnachricht Chatgruppe Gruppenchat Benachrichtigung Lesebestätigung Entschuldigung Absage Zusage Einladung E-Mail"
OBJP = "Kerze Kostüm Gastgeschenk Handyhülle Decke Zelt Liegestuhl Reisetasche Handtuch Hängematte Kuscheldecke Schlafanzug"
FEEL_EV = "Überraschung Enttäuschung Vorfreude Aufregung Freude Sorge Angst Hoffnung Zweifel Stolz"
CONF = "Streit Zoff Ärger Krach Missverständnis Vorwurf Wutanfall Panne Peinlichkeit Ruhestörung Streik Zugausfall Flugverspätung Autopanne"
HOMEP = "Wohnzimmer Schlafzimmer Flur Keller Hinterhof Treppenhaus Hausflur Balkon Küche Bad Garten"

F9 = "familie_streit"
# (base id, case, text, verb pair, trigger, pool, cefr, domains, register, tone)
STD = [
 # ---------------- nominative (verb written into the sentence) ----------------
 ("nom.anrufen.fam", "nom", "Am Sonntagabend {v} ___ schon wieder an.", ("ruft", "rufen"), SUBJ, FAM, "A2", ["familie_streit", "familie"], "informal", "pos"),
 ("nom.kommen.geburtstag", "nom", "Zum Geburtstag {v} ___ extra aus Hamburg.", ("kommt", "kommen"), SUBJ, FAM + " Freund Freundin", "A1", ["familie", "party"], "neutral", "pos"),
 ("nom.streiten.essen", "nom", "Beim Abendessen {v} ___ wieder über Politik.", ("streitet", "streiten"), SUBJ, FAM, "A2", ["familie_streit"], "informal", "pos"),
 ("nom.meckern.auto", "nom", "Im Auto {v} ___ die ganze Fahrt.", ("meckert", "meckern"), SUBJ, KIDS + " " + FAM, "B1", ["familie_streit", "urlaub"], "informal", "pos"),
 ("nom.einschlafen.sofa", "nom", "Nach dem Essen {v} ___ vor dem Fernseher ein.", ("schläft", "schlafen"), SUBJ, FAM + " Freund", "A2", ["familie", "langeweile"], "informal", "pos"),
 ("nom.laufen.wohnzimmer", "nom", "Im Wohnzimmer {v} ___ schon seit Stunden.", ("läuft", "laufen"), SUBJ, HOUSEDEV, "A2", ["wohnen", "familie_streit", "nachbarn"], "informal", "pos"),
 ("nom.klingeln.tuer", "nom", "Mitten in der Nacht {v} ___ an der Tür.", ("klingelt", "klingeln"), SUBJ, NEIGH + " Gast Freund Freundin", "A2", ["nachbarn", "party"], "informal", "pos"),
 ("nom.kommen.party", "nom", "Zur Party {v} ___ erst sehr spät.", ("kommt", "kommen"), SUBJ, GUEST, "A1", ["party", "freunde"], "neutral", "pos"),
 ("nom.tanzen.fläche", "nom", "Auf der Tanzfläche {v} ___ bis Mitternacht.", ("tanzt", "tanzen"), SUBJ, GUEST, "A2", ["party"], "informal", "pos"),
 ("nom.feiern.kneipe", "nom", "In der Kneipe {v} ___ bis in die Nacht.", ("feiert", "feiern"), SUBJ, GUEST + " Fan", "A2", ["party", "freunde"], "informal", "pos"),
 ("nom.dauern.fahrt", "nom", "Wegen der Baustelle {v} ___ ewig.", ("dauert", "dauern"), SUBJ, "Autofahrt Zugfahrt Heimweg Sicherheitskontrolle Fahrt Reise Spaziergang Warteschlange Anmeldung", "A2", ["urlaub", "mobilitaet", "stadt"], "informal", "pos"),
 ("nom.ausfallen.streik", "nom", "Wegen des Streiks {v} ___ heute aus.", ("fällt", "fallen"), SUBJ, VEHIC, "A2", ["urlaub", "mobilitaet"], "neutral", "pos"),
 ("nom.liegen.strand", "nom", "Am Strand {v} ___ den ganzen Tag in der Sonne.", ("liegt", "liegen"), SUBJ, TOUR + " " + KIDS, "A1", ["urlaub", "reisen"], "neutral", "pos"),
 ("nom.stehen.stau", "nom", "Auf der Autobahn {v} ___ im Stau.", ("steht", "stehen"), SUBJ, "Auto Bus Wohnmobil Mietwagen Taxi Abschleppwagen Zug Fahrer Fahrerin", "A1", ["urlaub", "mobilitaet"], "neutral", "pos"),
 ("nom.langweilen.wandern", "nom", "Beim Wandern {v} sich ___ schnell.", ("langweilt", "langweilen"), SUBJ, KIDS + " Freund Freundin", "A2", ["langeweile", "familie_streit"], "informal", "pos"),
 ("nom.spielen.abend", "nom", "Am Spieleabend {v} ___ am liebsten Karten.", ("spielt", "spielen"), SUBJ, FAM + " " + KIDS, "A2", ["langeweile", "familie"], "informal", "pos"),
 ("nom.piepen.tisch", "nom", "Auf dem Tisch {v} ___ schon wieder.", ("piept", "piepen"), SUBJ, "Handy Wecker Navi Spülmaschine Waschmaschine Telefon Lautsprecher Controller", "A2", ["social_media", "wohnen"], "informal", "pos"),
 ("nom.laut.haus", "nom", "Im Haus {v} ___ viel zu laut.", ("ist", "sind"), SUBJ, "Musikanlage Fernseher Bohrmaschine Staubsauger Klingel Lautsprecher Waschmaschine Radio", "A2", ["nachbarn", "wohnen"], "informal", "pos"),
 ("nom.warten.bahnsteig", "nom", "Auf dem Bahnsteig {v} ___ schon seit einer Stunde.", ("wartet", "warten"), SUBJ, TOUR + " " + KIDS, "A2", ["urlaub", "mobilitaet"], "neutral", "pos"),
 ("nom.nerven.treppenhaus", "nom", "Im Treppenhaus {v} ___ schon wieder laut.", ("ist", "sind"), SUBJ, NERV, "B1", ["nachbarn", "familie_streit"], "informal", "pos"),
 ("nom.verspaeten.bahnhof", "nom", "Am Bahnhof {v} ___ mal wieder zu spät.", ("kommt", "kommen"), SUBJ, VEHIC, "B1", ["urlaub", "mobilitaet", "berlin"], "informal", "pos"),
 ("nom.knacken.strom", "nom", "Mitten im Film {v} ___ aus.", ("geht", "gehen"), SUBJ, "Fernseher Radio Lautsprecher Spielkonsole Musikanlage Licht Computer Handy", "A2", ["langeweile", "wohnen"], "informal", "pos"),
 ("nom.beginnen.fest", "nom", "Am Samstagabend {v} ___ schon um sieben.", ("beginnt", "beginnen"), SUBJ, PARTYEV, "A2", ["party", "freizeit"], "neutral", "pos"),
 ("nom.stattfinden.koeln", "nom", "Im Februar {v} ___ in der Stadt statt.", ("findet", "finden"), SUBJ, "Karnevalsumzug Rosenmontagszug Flohmarkt Weihnachtsmarkt Konzert Festival Straßenfest Stadtfest Party Fete", "A2", ["koeln", "berlin"], "neutral", "pos"),
 ("nom.eskalieren.diskussion", "nom", "Beim Familienessen {v} ___ ganz schnell.", ("eskaliert", "eskalieren"), SUBJ, "Streit Diskussion Debatte Missverständnis Gespräch Vorwurf", "B2", ["familie_streit"], "informal", "pos"),
 ("nom.vorbeikommen.besuch", "nom", "Spontan {v} ___ am Wochenende vorbei.", ("kommt", "kommen"), SUBJ, FAM + " Freund Freundin Nachbar Nachbarin Cousin", "A2", ["freunde", "familie"], "informal", "pos"),
 ("nom.sitzen.sofa", "nom", "Auf dem Sofa {v} ___ gerade ganz ruhig.", ("sitzt", "sitzen"), SUBJ, KIDS + " Freund Freundin Mitbewohner Mitbewohnerin Bruder", "A1", ["langeweile", "wohnen"], "informal", "pos"),
]

MASS = []

def run():
    fn.set_life(True, LIFE_BANK)
    try:
        for base, case, text, vp, trig, pool_s, cefr, doms, reg, tone in STD:
            fn.MODE["tone"] = tone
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
                    emit(base + ".strong.pl.01", case, "pl", text, trig, max(cefr, "B2", key=fn.LV.index), doms, pl_pool, ["none"], [1, 2], "formal", None, True)
        for base, case, text, verb, trig, pool_s, cefr, doms, reg, tone in MASS:
            fn.MODE["tone"] = tone
            nouns = [x for x in pool_s.split() if x in NOUNS and NOUNS[x].get("singular_only")]
            emit(base + ".01", case, "sg", text, trig, cefr, doms, nouns, ["none"], [1, 2], reg, None, True, verb=verb)
    finally:
        fn.set_life(False)

# ---------------- accusative, dative, genitive ----------------
STD += [
 # accusative: people
 ("akk.besuchen.fam", "akk", "Am Sonntag besuchen wir ___ .", None, TV("besuchen", "akk"), FAM, "A1", ["familie"], "neutral", "pos"),
 ("akk.einladen.party", "akk", "Zum Grillen laden wir ___ ein.", None, TV("einladen", "akk"), FRI, "A1", ["party", "freunde"], "neutral", "pos"),
 ("akk.vermissen.urlaub", "akk", "Unterwegs vermisse ich ___ sehr.", None, TV("vermissen", "akk"), FAM + " " + FRI, "A2", ["gefuehle", "urlaub"], "neutral", "pos"),
 ("akk.abholen.bahnhof", "akk", "Nachts holt Jonas ___ gern ab.", None, CX("abholen", "akk", "Bei „abholen“ steht das Objekt im Akkusativ."), FRI + " " + KIDS, "A2", ["party", "freunde"], "informal", "pos"),
 ("akk.umarmen.begruessung", "akk", "Strahlend umarmt Lena ___ .", None, TV("umarmen", "akk"), KIDS + " " + FAM, "A2", ["familie"], "neutral", "pos"),
 ("akk.troesten.streit", "akk", "Liebevoll tröstet Tim ___ .", None, TV("trösten", "akk"), KIDS + " Freund Freundin", "A2", ["familie_streit", "gefuehle"], "neutral", "neg"),
 ("akk.ueberraschen.geburtstag", "akk", "Am Samstag überraschen wir ___ .", None, TV("überraschen", "akk"), FAM + " " + FRI, "A2", ["party", "familie"], "neutral", "pos"),
 ("akk.stoeren.laerm", "akk", "Samstags stört das laute Gelächter ___ besonders.", None, TV("stören", "akk"), NEIGH + " " + FAM, "B1", ["nachbarn", "wohnen"], "neutral", "neg"),
 ("akk.nerven.tante", "akk", "Mit ihrem ewigen Gemeckere nervt Lena ___ schon lange.", None, TV("nerven", "akk"), KIDS + " " + FRI, "B1", ["familie_streit"], "informal", "neg"),
 ("akk.enttaeuschen.absage", "akk", "Leider enttäuscht Lena ___ .", None, TV("enttäuschen", "akk"), FRI + " " + FAM, "B1", ["freunde", "gefuehle"], "neutral", "neg"),
 ("akk.langweilen.serie", "akk", "Nachmittags langweilt das ewige Warten ___ .", None, TV("langweilen", "akk"), KIDS + " " + FRI, "B1", ["langeweile"], "informal", "neg"),
 ("akk.ertragen.treppenhaus", "akk", "Auf Dauer ertrage ich ___ kaum.", None, CX("ertragen", "akk", "Bei „ertragen“ steht das Objekt im Akkusativ."), NERV, "B2", ["nachbarn", "gefuehle"], "informal", "neg"),
 ("akk.meiden.party", "akk", "Meistens meidet Lena ___ .", None, CX("meiden", "akk", "Bei „meiden“ steht das Objekt im Akkusativ."), NERV, "B1", ["party", "freunde"], "informal", "neg"),
 # accusative: things, places, events
 ("akk.kaufen.party", "akk", "Für Samstag kaufen wir ___ .", None, TV("kaufen", "akk"), FOODP, "A1", ["party", "essen"], "neutral", "pos"),
 ("akk.mitbringen.grillabend", "akk", "Zum Grillen bringt Tim ___ mit.", None, CX("mitbringen", "akk", "Bei „mitbringen“ steht das Objekt im Akkusativ."), FOODP, "A2", ["party"], "informal", "pos"),
 ("akk.packen.reise", "akk", "Für unterwegs packe ich ___ ein.", None, TV("packen", "akk"), OBJP, "A2", ["urlaub"], "neutral", "pos"),
 ("akk.buchen.hotel", "akk", "Für die Ferien buchen wir ___ .", None, TV("buchen", "akk"), "Ferienwohnung Hotelzimmer Unterkunft Hotel Campingplatz Wohnmobil", "A2", ["urlaub"], "neutral", "pos"),
 ("akk.verpassen.zug", "akk", "Leider verpasst Jonas ___ .", None, TV("verpassen", "akk"), VEHIC, "A2", ["urlaub", "mobilitaet"], "neutral", "neg"),
 ("akk.bestellen.imbiss", "akk", "Hungrig bestellt Tim ___ .", None, TV("bestellen", "akk"), FOODB, "A2", ["berlin", "essen"], "neutral", "pos"),
 ("akk.essen.pause", "akk", "Mittags essen wir ___ .", None, CX("essen", "akk", "Bei „essen“ steht das Objekt im Akkusativ."), FOODB, "A2", ["berlin", "essen"], "informal", "pos"),
 ("akk.sehen.hotel", "akk", "Von hier aus sehen wir ___ .", None, TV("sehen", "akk"), BERLINP + " " + KOELNP, "A2", ["berlin", "koeln", "urlaub"], "neutral", "pos"),
 ("akk.besuchen.stadt", "akk", "Am Samstag besuchen wir ___ .", None, TV("besuchen", "akk"), BERLINP + " " + KOELNP + " Stadion Museum Theater Kino", "A2", ["berlin", "koeln", "stadt"], "neutral", "pos"),
 ("akk.nehmen.hotel", "akk", "Ab hier nehmen wir ___ .", None, TV("nehmen", "akk"), VEHIC, "A2", ["berlin", "mobilitaet"], "neutral", "pos"),
 ("akk.mieten.rundreise", "akk", "Vor Ort mieten wir ___ .", None, CX("mieten", "akk", "Bei „mieten“ steht das Objekt im Akkusativ."), "Mietwagen Wohnmobil Taxi Auto Fahrrad Zelt Roller", "A2", ["urlaub"], "neutral", "pos"),
 ("akk.nutzen.hotel", "akk", "Unterwegs nutzen wir ___ oft.", None, TV("nutzen", "akk"), "Navi Handy App Lautsprecher Fernseher Radio Kamera Controller", "A2", ["urlaub", "social_media"], "neutral", "pos"),
 ("akk.schreiben.abend", "akk", "Später schreibe ich ___ .", None, TV("schreiben", "akk"), SOCMSG, "A1", ["social_media"], "neutral", "pos"),
 ("akk.loeschen.chat", "akk", "Aus Versehen lösche ich ___ .", None, CX("löschen", "akk", "Bei „löschen“ steht das Objekt im Akkusativ."), SOCDOC, "A2", ["social_media"], "informal", "pos"),
 ("akk.posten.abend", "akk", "Danach poste ich ___ .", None, CX("posten", "akk", "Bei „posten“ steht das Objekt im Akkusativ."), SOCDOC, "A2", ["social_media"], "informal", "pos"),
 ("akk.hoeren.heimweg", "akk", "Unterwegs höre ich ___ .", None, TV("hören", "akk"), "Playlist Podcast Hörbuch Lied Radio Konzert", "A1", ["social_media", "langeweile"], "neutral", "pos"),
 ("akk.gucken.abend", "akk", "Dann gucken wir ___ .", None, CX("gucken", "akk", "Bei „gucken“ steht das Objekt im Akkusativ."), "Film Serie Krimi Folge Staffel Lieblingsserie Video", "A1", ["langeweile", "social_media"], "informal", "pos"),
 ("akk.spielen.regen", "akk", "Wenn es regnet, spielen wir ___ .", None, CX("spielen", "akk", "Bei „spielen“ steht das Objekt im Akkusativ."), "Computerspiel Videospiel Handyspiel Kartenspiel Brettspiel Puzzle", "A1", ["langeweile", "familie"], "informal", "pos"),
 ("akk.reparieren.samstag", "akk", "Am Samstag repariert Tim ___ .", None, CX("reparieren", "akk", "Bei „reparieren“ steht das Objekt im Akkusativ."), HOUSEDEV + " Fahrrad Auto", "A2", ["wohnen", "familie"], "neutral", "neg"),
 ("akk.rufen.nacht", "akk", "Nachts rufen wir ___ .", None, CX("rufen", "akk", "Bei „rufen“ steht das Objekt im Akkusativ."), "Taxi Abschleppwagen Arzt Ärztin Hausmeister Vermieter Vermieterin Freund Freundin Nachbar", "A2", ["party", "urlaub"], "neutral", "pos"),
 ("akk.planen.wochenende", "akk", "Für Samstag planen wir ___ .", None, TV("planen", "akk"), "Städtetrip Ausflug Grillabend Spieleabend Familienausflug Radtour Wanderung Kneipentour Überraschung", "A2", ["freizeit", "urlaub"], "neutral", "pos"),
 ("akk.organisieren.geburtstag", "akk", "Für Lena organisiert Jonas ___ .", None, TV("organisieren", "akk"), "Überraschung Party Feier Grillabend Familienfeier Spieleabend Stammtisch Ausflug", "A2", ["party"], "neutral", "pos"),
 ("akk.feiern.freitag", "akk", "Am Freitag feiern wir ___ .", None, TV("feiern", "akk"), "Geburtstag Hochzeit Fest Party Fete Rosenmontag Weihnachten Familienfeier", "A1", ["party"], "neutral", "pos"),
 ("akk.mitnehmen.ausflug", "akk", "Für unterwegs nehmen wir ___ mit.", None, TV("nehmen", "akk"), OBJP, "A2", ["urlaub", "freizeit"], "neutral", "pos"),
 ("akk.trinken.abend", "akk", "Zum Schluss trinken wir ___ .", None, TV("trinken", "akk"), "Cocktail Limonade Saft Wein Bier Tee Kaffee", "A2", ["party", "freunde"], "neutral", "pos"),
 ("akk.suchen.innenstadt", "akk", "Mitten in Köln suchen wir ___ .", None, TV("suchen", "akk"), "Parkplatz Treffpunkt Taxi Kneipe Imbiss Bar Café Hotel", "A2", ["berlin", "stadt"], "neutral", "pos"),
 ("auf.warten.akk", "akk", "Auf ___ warte ich schon ewig.", None, TT("prep", "auf", "akk", "„warten auf“ ist eine feste Verbindung: „auf“ steht hier immer mit dem Akkusativ, auch wenn es keine Richtung gibt. Merke: Feste Verbindungen mit „auf“ stehen fast immer mit dem Akkusativ. Ausnahmen mit Dativ: bestehen auf, beruhen auf, basieren auf (etwas ruht auf einer Grundlage)."), VEHIC + " Freund Freundin", "A2", ["urlaub", "mobilitaet"], "neutral", "neg"),
 ("auf.lust.akk", "akk", "Auf ___ freue ich mich heute gar nicht.", None, TT("prep", "auf", "akk", "„sich freuen auf“ ist eine feste Verbindung: „auf“ steht hier immer mit dem Akkusativ, auch wenn es keine Richtung gibt. Merke: Feste Verbindungen mit „auf“ stehen fast immer mit dem Akkusativ. Ausnahmen mit Dativ: bestehen auf, beruhen auf, basieren auf (etwas ruht auf einer Grundlage)."), PARTYEV, "A2", ["party", "gefuehle"], "informal", "neg"),
 ("fuer.frei.akk", "akk", "Für ___ nehme ich mir frei.", None, TT("prep", "für", "akk", ""), "Hochzeit Familienfeier Party Städtetrip Konzert Festival Ausflug Trip", "A2", ["party", "urlaub"], "neutral", "pos"),
 ("ohne.urlaub.akk", "akk", "Ohne ___ fahre ich nicht weg.", None, TT("prep", "ohne", "akk", ""), "Handy Navi Kamera Reisetasche Handtuch Zelt Kuscheldecke Schlafanzug", "A2", ["urlaub"], "neutral", "pos"),
 ("gegen.nichts.akk", "akk", "Gegen ___ habe ich nichts.", None, TT("prep", "gegen", "akk", ""), FRI + " " + FAM, "B1", ["freunde", "nachbarn"], "informal", "pos"),
 ("um.sorge.akk", "akk", "Um ___ bin ich besorgt.", None, TT("prep", "um", "akk", ""), FAM + " " + KIDS, "A2", ["gefuehle", "familie"], "neutral", "any"),
 ("ueber.aufregen.akk", "akk", "Über ___ rege ich mich immer auf.", None, TT("prep", "über", "akk", "„sich aufregen über“ ist eine feste Verbindung: „über“ steht hier immer mit dem Akkusativ, auch wenn es keine Richtung gibt. Merke: Feste Verbindungen mit „über“ stehen immer mit dem Akkusativ (sprechen über, nachdenken über, sich freuen über)."), NERV, "B1", ["gefuehle", "nachbarn"], "informal", "neg"),
 # dative
 ("dat.helfen.umzug", "dat", "Am Samstag helfen wir ___ beim Kistenschleppen.", None, TV("helfen", "dat"), FRI + " " + FAM, "A1", ["freunde", "wohnen"], "neutral", "pos"),
 ("dat.gratulieren.geburtstag", "dat", "Heute gratulieren wir ___ herzlich.", None, TV("gratulieren", "dat"), FAM + " " + FRI, "A2", ["party"], "neutral", "pos"),
 ("dat.danken.gastgeber", "dat", "Zum Abschied danken wir ___ .", None, TV("danken", "dat"), GUEST, "A2", ["party"], "neutral", "pos"),
 ("dat.zuhoeren.kummer", "dat", "Bei Kummer hört Tim ___ geduldig zu.", None, TV("zuhören", "dat"), KIDS + " Freund Freundin", "A2", ["familie", "gefuehle"], "neutral", "neg"),
 ("dat.vertrauen.streit", "dat", "Seit gestern vertraut Lena ___ nicht mehr.", None, TV("vertrauen", "dat"), KIDS + " Freund Freundin", "A2", ["familie_streit"], "neutral", "neg"),
 ("dat.verzeihen.streit", "dat", "Irgendwann verzeiht Lena ___ .", None, TV("verzeihen", "dat"), KIDS + " " + FAM, "B1", ["familie_streit"], "neutral", "neg"),
 ("dat.widersprechen.essen", "dat", "Beim Essen widerspricht Lena ___ ständig.", None, TV("widersprechen", "dat"), FAM, "B1", ["familie_streit"], "informal", "neg"),
 ("dat.begegnen.treppenhaus", "dat", "Auf dem Weg begegne ich ___ ständig.", None, TV("begegnen", "dat"), NEIGH, "A2", ["nachbarn"], "neutral", "pos"),
 ("dat.gefallen.stadt", "dat", "In Berlin gefällt das Leben ___ sehr.", None, TV("gefallen", "dat"), TOUR + " " + KIDS, "A2", ["berlin", "urlaub"], "neutral", "pos"),
 ("dat.fehlen.reisen", "dat", "Unterwegs fehlt ___ manchmal das Zuhause.", None, TV("fehlen", "dat"), KIDS + " Freund Freundin", "A2", ["urlaub", "gefuehle"], "neutral", "neg"),
 ("dat.imponieren.party", "dat", "Beim Tanzen imponiert Jonas ___ mit seinen Schritten.", None, TV("imponieren", "dat"), GUEST, "B1", ["party"], "neutral", "pos"),
 ("dat.antworten.abend", "dat", "Später antworte ich ___ endlich.", None, TV("antworten", "dat"), FRI + " " + FAM, "A2", ["social_media"], "neutral", "pos"),
 ("dat.folgen.social", "dat", "Auf Social Media folge ich ___ .", None, TV("folgen", "dat"), "Freund Freundin Cousin Cousine Fan Schulfreund Schulfreundin Bruder Schwester", "A2", ["social_media"], "neutral", "pos"),
 ("dat.schenken.geburtstag", "dat", "Heute schenken wir ___ etwas Schönes.", None, TV("schenken", "dat"), FAM + " " + FRI, "A2", ["party", "familie"], "neutral", "pos"),
 ("dat.erzaehlen.kaffee", "dat", "Beim Spazierengehen erzähle ich ___ alles.", None, TV("erzählen", "dat"), FRI + " " + FAM, "A2", ["freunde"], "neutral", "pos"),
 ("dat.leihen.umzug", "dat", "Gern leihe ich ___ meinen Schlafsack.", None, TV("leihen", "dat"), FRI + " Nachbar", "A2", ["freunde", "wohnen"], "neutral", "pos"),
 ("dat.zeigen.stadt", "dat", "Gern zeigen wir ___ unsere Lieblingsorte.", None, TV("zeigen", "dat"), TOUR + " " + FRI, "A2", ["berlin", "koeln", "urlaub"], "neutral", "pos"),
 ("dat.empfehlen.brauhaus", "dat", "Gern empfehlen wir ___ ein gutes Lokal.", None, TV("empfehlen", "dat"), TOUR + " Freund Freundin", "B1", ["koeln", "urlaub"], "neutral", "pos"),
 ("dat.absagen.freund", "dat", "Leider sage ich ___ kurzfristig ab.", None, TV("absagen", "dat"), FRI + " Gastgeber Gastgeberin", "B1", ["freunde", "party"], "neutral", "neg"),
 ("dat.vorwerfen.streit", "dat", "Wütend wirft Lena ___ Faulheit vor.", None, TV("vorwerfen", "dat"), FAM, "B2", ["familie_streit"], "neutral", "neg"),
 ("dat.versprechen.reise", "dat", "Vor dem Abflug verspreche ich ___ eine Postkarte.", None, TV("versprechen", "dat"), FAM + " " + FRI, "B1", ["urlaub", "familie"], "neutral", "pos"),
 ("mit.festival.dat", "dat", "Mit ___ fahre ich nach Köln.", None, TT("prep", "mit", "dat", ""), FRI + " " + FAM, "A1", ["freunde", "party"], "neutral", "pos"),
 ("bei.uebernachten.dat", "dat", "Bei ___ übernachte ich am Samstag.", None, TT("prep", "bei", "dat", ""), FRI + " " + FAM, "A1", ["freunde", "familie"], "neutral", "pos"),
 ("von.gehoert.dat", "dat", "Von ___ habe ich lange nichts gehört.", None, TT("prep", "von", "dat", ""), FRI + " " + FAM + " Nachbar Nachbarin", "B1", ["freunde"], "neutral", "pos"),
 ("zu.schule.dat", "dat", "Zu ___ gehe ich gleich.", None, TT("prep", "zu", "dat", ""), FRI + " " + FAM, "A1", ["freunde"], "neutral", "pos"),
 ("neben.bus.dat", "dat", "Unterwegs sitze ich neben ___ .", None, TT("prep", "neben", "dat", ""), KIDS + " " + FRI + " " + TOUR, "A2", ["urlaub", "mobilitaet"], "neutral", "pos"),
 ("seit.panne.dat", "dat", "Seit ___ bin ich genervt.", None, TT("prep", "seit", "dat", ""), "Autopanne Reifenpanne Panne Streik Zugausfall Flugverspätung Ruhestörung Mieterhöhung Wutanfall Bahnstreik", "B1", ["urlaub", "gefuehle", "nachbarn"], "informal", "neg"),
 ("nach.party.dat", "dat", "Nach ___ bin ich immer müde.", None, TT("prep", "nach", "dat", ""), "Party Fete Kneipentour Familienfeier Hochzeit Zugfahrt Autofahrt Grillabend Spieleabend", "A2", ["party", "gefuehle"], "neutral", "pos"),
 # genitive
 ("gen.attr.laune", "gen", "Die Laune ___ ist heute nicht gut.", None, GENATTR_, FAM + " " + FRI + " " + KIDS, "B1", ["gefuehle", "familie_streit"], "informal", "any"),
 ("gen.attr.geburtstag", "gen", "Das Fest ___ ist am Samstag.", None, GENATTR_, FAM + " " + FRI, "B1", ["familie", "party"], "neutral", "any"),
 ("gen.attr.handy", "gen", "Das Handy ___ klingelt ständig.", None, GENATTR_, FAM + " " + FRI + " " + KIDS, "B1", ["social_media"], "informal", "any"),
 ("gen.attr.zimmer", "gen", "Das Zimmer ___ ist ein einziges Chaos.", None, GENATTR_, KIDS, "B1", ["familie_streit", "wohnen"], "informal", "any"),
 ("gen.attr.wohnung", "gen", "Die Wohnung ___ liegt im dritten Stock.", None, GENATTR_, FRI + " " + NEIGH + " " + FAM, "B1", ["wohnen", "nachbarn"], "neutral", "any"),
 ("gen.attr.lautstaerke", "gen", "Die Lautstärke ___ ist kaum auszuhalten.", None, GENATTR_, HOUSEDEV, "B1", ["nachbarn"], "informal", "neg"),
 ("gen.attr.eingang", "gen", "Der Eingang ___ ist gleich um die Ecke.", None, GENATTR_, NIGHT + " Hotel Campingplatz", "B1", ["party", "urlaub"], "neutral", "pos"),
 ("gen.attr.programm", "gen", "Das Programm ___ klingt gut.", None, GENATTR_, PARTYEV, "B1", ["party", "freizeit"], "neutral", "pos"),
 ("gen.attr.stimmung", "gen", "Die Stimmung ___ ist ziemlich gut.", None, GENATTR_, PARTYEV, "B1", ["party"], "informal", "pos"),
 ("gen.wegen.panne", "gen", "Wegen ___ kommen wir zu spät.", None, TT("prep", "wegen", "gen", ""), "Autopanne Reifenpanne Panne Streik Zugausfall Flugverspätung Bahnstreik Peinlichkeit", "B1", ["urlaub", "mobilitaet"], "neutral", "neg"),
 ("gen.trotz.panne", "gen", "Trotz ___ sind alle gut gelaunt.", None, TT("prep", "trotz", "gen", ""), "Autopanne Reifenpanne Panne Streik Zugausfall Flugverspätung Bahnstreik Peinlichkeit", "B2", ["urlaub", "gefuehle"], "neutral", "neg"),
 ("gen.waehrend.fahrt", "gen", "Während ___ schlafen alle.", None, TT("prep", "während", "gen", ""), "Autofahrt Zugfahrt Reise Rundreise Flug Wanderung Spaziergang Radtour Heimweg", "B1", ["urlaub"], "neutral", "pos"),
 ("gen.statt.party", "gen", "Statt ___ bleiben wir heute zu Hause.", None, TT("prep", "statt", "gen", ""), PARTYEV, "B1", ["party", "langeweile"], "neutral", "neg"),
 ("gen.wegen.geraet", "gen", "Wegen ___ kann ich nachts nicht schlafen.", None, TT("prep", "wegen", "gen", ""), HOUSEDEV, "B1", ["nachbarn"], "neutral", "neg"),
 ("gen.wegen.nachbar", "gen", "Wegen ___ bin ich oft genervt.", None, TT("prep", "wegen", "gen", ""), NEIGH + " " + NERV, "B1", ["nachbarn", "gefuehle"], "informal", "neg"),
 ("gen.aufgrund.streik", "gen", "Aufgrund ___ fährt heute fast nichts.", None, TT("prep", "aufgrund", "gen", ""), "Streik Bahnstreik Zugausfall Panne Autopanne Peinlichkeit Ruhestörung", "B2", ["mobilitaet", "urlaub"], "neutral", "neg"),
]
MASS += [
 # base, case, text (verb written in), verb, trigger, pool, cefr, domains, register, tone
 ("nom.herrschen.streit", "nom", "Beim Abendessen herrscht ___ .", "herrscht", SUBJ, "Streit Ruhe Chaos Langeweile Unordnung Krach Nervosität Panik Stress Frust Ärger", "A2", ["familie_streit"], "informal", "neg"),
 ("nom.aufkommen.fahrt", "nom", "Auf der Fahrt kommt schnell ___ auf.", "kommt", SUBJ, "Langeweile Streit Stress Panik Nervosität Frust Ärger Heimweh", "B1", ["langeweile", "urlaub", "familie_streit"], "informal", "neg"),
 ("nom.entstehen.treppenhaus", "nom", "Im Treppenhaus entsteht abends ___ .", "entsteht", SUBJ, "Lärm Krach Streit Chaos Unordnung Straßenlärm Ärger", "B1", ["nachbarn"], "informal", "neg"),
 ("nom.herrschen.umzug", "nom", "Nach dem Umzug herrscht überall ___ .", "herrscht", SUBJ, "Chaos Unordnung Ruhe Stress Langeweile Krach", "A2", ["wohnen"], "neutral", "neg"),
 ("nom.wachsen.warten", "nom", "Beim Warten wächst langsam ___ .", "wächst", SUBJ, "Frust Wut Ärger Nervosität Langeweile Panik", "B1", ["urlaub", "gefuehle"], "neutral", "neg"),
 ("nom.fehlen.zuhause", "nom", "Zu Hause fehlt manchmal ___ .", "fehlt", SUBJ, "Ruhe Humor Vertrauen Geld Zeit Lust Mut", "A2", ["familie", "gefuehle"], "neutral", "any"),
 ("nom.steigen.hitze", "nom", "Bei der Hitze steigt ___ .", "steigt", SUBJ, "Wut Frust Ärger Nervosität Durst Hunger Stress Lautstärke Panik", "B1", ["gefuehle", "natur"], "neutral", "neg"),
 ("akk.spueren.reise", "akk", "Vor dem Aufbruch spüre ich ___ .", None, CX("spüren", "akk", "Bei „spüren“ steht das Objekt im Akkusativ."), "Nervosität Vorfreude Panik Heimweh Müdigkeit Hunger Durst Eifersucht Wut Trauer Erleichterung Stolz", "A2", ["gefuehle", "urlaub"], "neutral", "any"),
 ("akk.haben.streit", "akk", "Seit heute früh habe ich ___ .", None, TV("haben", "akk"), "Wut Frust Ärger Trauer Heimweh Müdigkeit Hunger Durst Panik Eifersucht", "A1", ["gefuehle", "familie_streit"], "neutral", "any"),
 ("akk.gibt.party", "akk", "Samstags servieren wir ___ .", None, CX("servieren", "akk", "Bei „servieren“ steht das Objekt im Akkusativ."), "Sekt Kölsch Obst Eis Kaffee Wasser Milch Gemüse", "A1", ["party", "essen"], "neutral", "pos"),
 ("akk.trinken.brauhaus", "akk", "In Köln trinken wir ___ .", None, TV("trinken", "akk"), "Kölsch Wasser Kaffee Milch Sekt", "A1", ["koeln", "party"], "neutral", "pos"),
 ("akk.vermeiden.streit", "akk", "Künftig vermeiden wir ___ .", None, TV("vermeiden", "akk"), "Streit Zoff Ärger Krach Stress Lärm Chaos Quatsch Blödsinn", "B1", ["familie_streit"], "informal", "neg"),
 ("akk.brauchen.urlaub", "akk", "Ab morgen brauche ich vor allem ___ .", None, TV("brauchen", "akk"), "Ruhe Sonne Erholung Schlaf Sport Humor Eis Kaffee Hilfe", "A1", ["urlaub", "gefuehle"], "neutral", "pos"),
 ("akk.brauchen.umzug", "akk", "Nach dem Einzug brauchen wir ___ .", None, TV("brauchen", "akk"), "Ruhe Hilfe Geld Zeit Unterstützung Wasser Kaffee Schlaf", "A2", ["wohnen", "familie"], "neutral", "pos"),
 ("ueber.aergern.mass", "akk", "Unterwegs ärgern wir uns über ___ .", None, TT("prep", "über", "akk", "„sich ärgern über“ ist eine feste Verbindung: „über“ steht hier immer mit dem Akkusativ, auch wenn es keine Richtung gibt. Merke: Feste Verbindungen mit „über“ stehen immer mit dem Akkusativ (sprechen über, nachdenken über, sich freuen über)."), "Lärm Müll Stress Verkehr Unordnung Krach Lautstärke Chaos Straßenlärm", "B1", ["mobilitaet", "nachbarn"], "informal", "neg"),
 ("ohne.abend.mass", "akk", "Ohne ___ wird es schnell langweilig.", None, TT("prep", "ohne", "akk", ""), "Musik Humor Sekt Kölsch Eis Kaffee Ruhe", "A2", ["party"], "informal", "pos"),
 ("gegen.helfen.mass", "akk", "Gegen ___ hilft nur ein Nickerchen.", None, TT("prep", "gegen", "akk", ""), "Müdigkeit Heimweh Langeweile Stress Hunger Durst Nervosität Fieber Jetlag Lärm", "A2", ["gefuehle", "gesundheit"], "informal", "any"),
 ("fuer.zeit.mass", "akk", "Für ___ habe ich keinen Nerv.", None, TT("prep", "für", "akk", ""), "Streit Quatsch Blödsinn Unsinn Mist Zoff Ärger Chaos Stress", "A2", ["gefuehle", "familie_streit"], "informal", "neg"),
 ("vor.schlafen.mass", "dat", "Vor ___ kann ich nicht schlafen.", None, TT("prep", "vor", "dat", "Hier nennt „vor“ keinen Ort, sondern den Grund (nicht schlafen können wegen …). In diesem Sinn steht „vor“ immer mit dem Dativ."), "Nervosität Panik Wut Hunger Durst Vorfreude Lärm Straßenlärm Heimweh", "B1", ["gefuehle"], "neutral", "any"),
 ("bei.gehen.mass", "dat", "Bei ___ gehe ich lieber früh nach Hause.", None, TT("prep", "bei", "dat", ""), "Lärm Streit Krach Zoff Stress Straßenlärm Kälte Regen", "B1", ["party", "nachbarn"], "informal", "neg"),
 ("mit.tag.mass", "dat", "Mit ___ fängt es gut an.", None, TT("prep", "mit", "dat", ""), "Kaffee Musik Sport Frühstück Sonne Ruhe Humor Milch Obst", "A2", ["alltag", "gefuehle"], "neutral", "pos"),
 ("nach.ruhe.mass", "dat", "Nach ___ brauche ich Ruhe.", None, TT("prep", "nach", "dat", ""), "Streit Krach Stress Zoff Lärm Verkehr Chaos", "B1", ["familie_streit"], "neutral", "neg"),
 ("seit.stimmung.mass", "dat", "Seit ___ ist die Laune schlecht.", None, TT("prep", "seit", "dat", ""), "Streit Zoff Krach Ärger Frust Stress Chaos Unordnung", "B1", ["familie_streit"], "neutral", "neg"),
 ("von.genug.mass", "dat", "Von ___ habe ich genug.", None, TT("prep", "von", "dat", ""), "Streit Zoff Ärger Krach Stress Lärm Quatsch Unsinn Mist", "B1", ["gefuehle", "familie_streit"], "informal", "neg"),
 ("aus.ernst.mass", "dat", "Aus ___ wird manchmal richtiger Ärger.", None, TT("prep", "aus", "dat", ""), "Streit Quatsch Blödsinn Unsinn Zoff Krach Mist", "B1", ["familie_streit"], "informal", "neg"),
 ("gen.wegen.langeweile", "gen", "Wegen ___ bleiben wir heute zu Hause.", None, TT("prep", "wegen", "gen", ""), "Regen Schnee Hitze Kälte Müdigkeit Langeweile Stress Lärm", "B1", ["langeweile", "natur"], "neutral", "neg"),
 ("gen.trotz.muede", "gen", "Trotz ___ haben wir bis spät gefeiert.", None, TT("prep", "trotz", "gen", ""), "Müdigkeit Regen Kälte Hitze Lärm Stress Heimweh Nervosität Hunger", "B2", ["party"], "neutral", "any"),
 ("gen.aufgrund.party", "gen", "Aufgrund ___ fällt die Party aus.", None, TT("prep", "aufgrund", "gen", ""), "Regen Schnee Lärm Müdigkeit Hitze Kälte Stress", "B2", ["party"], "neutral", "neg"),
]

# ---------------- pronoun frames (appended to frames_pron2.G, number_cue fixed) ----------------
import frames_src as fs
import frames_pron2 as fp2
from frames_pron2 import fr as pfr, T as PT_, CONS, PG, VV, K
P8N = ["1sg", "2sg", "3sg_m", "3sg_f", "3sg_n", "1pl", "2pl", "3pl"]
PRIV = fs.PRE_PRIV
def conj8(ich, du, er, wir, ihr, sie=None):
    sie = sie or wir
    return dict(zip(P8N, [ich, du, er, er, er, wir, ihr, sie]))
for i, t, v, c, d in [
 ("pron.nom.party.01", "{pre} Am Samstag {v} ___ zur Party.", conj8("komme", "kommst", "kommt", "kommen", "kommt"), "A1", ["party", "freunde"]),
 ("pron.nom.streiten.01", "{pre} Beim Essen {v} ___ schon wieder.", conj8("streite", "streitest", "streitet", "streiten", "streitet"), "A2", ["familie_streit"]),
 ("pron.nom.strand.01", "{pre} Im Urlaub {v} ___ den ganzen Tag am Strand.", conj8("liege", "liegst", "liegt", "liegen", "liegt"), "A1", ["urlaub"]),
 ("pron.nom.muede.01", "{pre} Nach der Party {v} ___ total müde.", conj8("bin", "bist", "ist", "sind", "seid"), "A2", ["party", "gefuehle"]),
 ("pron.nom.sauer.01", "{pre} Heute {v} ___ richtig sauer.", conj8("bin", "bist", "ist", "sind", "seid"), "A1", ["gefuehle"]),
 ("pron.nom.langweilig.01", "{pre} Zu Hause {v} ___ ziemlich allein und müde.", conj8("bin", "bist", "ist", "sind", "seid"), "A1", ["langeweile", "gefuehle"]),
 ("pron.nom.tanzen.01", "{pre} Auf Partys {v} ___ am liebsten die ganze Nacht.", conj8("tanze", "tanzt", "tanzt", "tanzen", "tanzt"), "A2", ["party"]),
 ("pron.nom.meckern.01", "{pre} Im Stau {v} ___ nur noch.", conj8("meckere", "meckerst", "meckert", "meckern", "meckert"), "B1", ["urlaub", "familie_streit"]),
 ("pron.nom.chatten.01", "{pre} Abends {v} ___ stundenlang mit Freunden.", conj8("chatte", "chattest", "chattet", "chatten", "chattet"), "A2", ["social_media", "freunde"]),
]:
    pfr(i, t, PG("nom", P8N), fs.SUBJ_P, c, d, slots={"pre": PRIV, "v": {p: v[p] for p in P8N}}, reg="informal")
def ACC(i, t, verb, c, d, trig=None, reg="neutral"):
    pfr(i, t, PG("akk", P8N), trig or PT_("verb", verb, "akk"), c, d, slots={"pre": PRIV}, reg=reg)
def DAT(i, t, verb, c, d, trig=None, reg="neutral"):
    pfr(i, t, PG("dat", P8N), trig or PT_("verb", verb, "dat"), c, d, slots={"pre": PRIV}, reg=reg)
ACC("pron.akk.anrufen.sonntag.01", "{pre} Meine Oma ruft ___ jeden Sonntag an.", "anrufen", "A2", ["familie"])
ACC("pron.akk.nerven.nachbar.01", "{pre} Der Nachbar nervt ___ mit seiner Musik.", "nerven", "B1", ["nachbarn", "familie_streit"], reg="informal")
ACC("pron.akk.ueberraschen.geburtstag.01", "{pre} Zum Geburtstag überraschen wir ___ mit einem Kuchen.", "überraschen", "A2", ["party", "familie"])
ACC("pron.akk.abholen.bahnhof.01", "{pre} Jonas holt ___ nachts vom Bahnhof ab.", "abholen", "A2", ["freunde", "urlaub"], trig=CONS("abholen", "Bei „abholen“ steht das Objekt im Akkusativ."))
ACC("pron.akk.aergern.streit.01", "{pre} Der Streit ärgert ___ immer noch.", "ärgern", "B1", ["familie_streit", "gefuehle"])
ACC("pron.akk.vermissen.oma.01", "{pre} Die Großmutter vermisst ___ sehr.", "vermissen", "A2", ["familie", "gefuehle"])
ACC("pron.akk.langweilen.stau.01", "{pre} Im Stau langweilt die Fahrt ___ .", "langweilen", "B1", ["langeweile", "urlaub"], reg="informal")
ACC("pron.akk.einladen.party.01", "{pre} Lena lädt ___ zur Party ein.", "einladen", "A1", ["party", "freunde"])
ACC("pron.akk.troesten.kummer.01", "{pre} Nach dem Streit tröstet Tim ___ .", "trösten", "A2", ["familie_streit", "gefuehle"])
ACC("pron.akk.enttaeuschen.absage.01", "{pre} Die Absage enttäuscht ___ sehr.", "enttäuschen", "B1", ["freunde", "gefuehle"])
DAT("pron.dat.schenken.oma.01", "{pre} Zum Geburtstag schenkt Oma ___ ein Buch.", "schenken", "A1", ["familie", "party"])
DAT("pron.dat.gefallen.party.01", "{pre} Die Party gefällt ___ richtig gut.", "gefallen", "A2", ["party"])
DAT("pron.dat.helfen.umzug.02", "{pre} Beim Umzug hilft Papa ___ .", "helfen", "A1", ["freunde", "wohnen"])
DAT("pron.dat.verzeihen.streit.01", "{pre} Nach dem Streit verzeiht Mama ___ sofort.", "verzeihen", "B1", ["familie_streit"])
DAT("pron.dat.fehlen.familie.01", "{pre} Im Urlaub fehlt die Familie ___ sehr.", "fehlen", "A2", ["urlaub", "gefuehle"])
DAT("pron.dat.gehoeren.handy.01", "{pre} Das Handy auf dem Sofa gehört ___ .", "gehören", "A1", ["social_media", "wohnen"])
DAT("pron.dat.begegnen.party.01", "{pre} Auf der Party begegnet Lena ___ endlich.", "begegnen", "B1", ["party"])
DAT("pron.dat.antworten.nachricht.01", "{pre} Lena antwortet ___ erst morgen.", "antworten", "A2", ["social_media", "freunde"])
DAT("pron.dat.vorwerfen.faul.01", "{pre} Im Streit wirft Tim ___ Faulheit vor.", "vorwerfen", "B2", ["familie_streit"])
DAT("pron.dat.zuhoeren.kummer.01", "{pre} Bei Kummer hört Mama ___ immer zu.", "zuhören", "A2", ["familie", "gefuehle"])
# feelings with the dative: "Mir ist langweilig."  (no verb in the sentence that governs the case)
DEMP = {"1sg": "Mir", "2sg": "Dir", "3sg_m": "Ihm", "3sg_f": "Ihr", "3sg_n": "Ihm", "1pl": "Uns", "2pl": "Euch", "3pl": "Ihnen"}
for i, t, d_, c in [("pron.dat.langweilig.01", "{pre} Heute ist ___ langweilig.", ["langeweile"], "A1"), ("pron.dat.kalt.01", "{pre} Draußen ist ___ viel zu kalt.", ["gefuehle", "natur"], "A1"),
                    ("pron.dat.schlecht.01", "{pre} Nach der Fahrt ist ___ schlecht.", ["gefuehle", "gesundheit", "urlaub"], "A1"), ("pron.dat.warm.01", "{pre} Im Zug ist ___ viel zu warm.", ["urlaub", "gefuehle"], "A1")]:
    pfr(i, t, PG("dat", P8N), CONS("dativ_empfindung", "Bei „kalt“, „warm“, „schlecht“ oder „langweilig“ steht die Person im Dativ."), c, d_, slots={"pre": PRIV}, reg="informal")
pfr("pron.dat.gehen.es.01", "{pre} Wie geht es ___ ?", PG("dat", P8N), CONS("wie_geht_es", "Bei „Wie geht es …?“ steht die Person im Dativ."), "A1", ["gefuehle", "freunde"], slots={"pre": PRIV})
pfr("pron.dat.kopf.01", "{pre} Seit dem Streit tut ___ der Kopf weh.", PG("dat", P8N), CONS("koerperteil_dativ", "Bei Schmerzen im Körper steht die Person im Dativ."), "A2", ["gesundheit", "familie_streit"], slots={"pre": PRIV})
# reflexive
fp2.rf("refl.akk.aergern.musik.02", "{s} ___ über die laute Musik.", "akk", "sich_ärgern", "A2", ["nachbarn", "gefuehle"],
   "Ich ärgere", "Du ärgerst", {"3sg_m": "Der Nachbar ärgert", "3sg_f": "Die Nachbarin ärgert", "3pl": "Die Nachbarn ärgern"}, "Wir ärgern", "Ihr ärgert")
fp2.rf("refl.akk.freuen.party.02", "{s} ___ schon auf die Party.", "akk", "sich_freuen", "A1", ["party", "freunde"],
   "Ich freue", "Du freust", {"3sg_m": "Der Bruder freut", "3sg_f": "Die Schwester freut", "3sg_n": "Das Kind freut", "3pl": "Die Kinder freuen"}, "Wir freuen", "Ihr freut")
fp2.rf("refl.akk.treffen.kneipe.02", "{s} ___ am Freitag mit Freunden in der Kneipe.", "akk", "sich_treffen", "A1", ["freunde", "party"],
   "Ich treffe", "Du triffst", {"3sg_m": "Der Bruder trifft", "3sg_f": "Die Schwester trifft", "3pl": "Die Cousins treffen"}, "Wir treffen", "Ihr trefft")
fp2.rf("refl.akk.entspannen.strand.02", "{s} ___ im Urlaub am Strand.", "akk", "sich_entspannen", "A2", ["urlaub"],
   "Ich entspanne", "Du entspannst", {"3sg_m": "Der Opa entspannt", "3sg_f": "Die Oma entspannt", "3pl": "Die Kinder entspannen"}, "Wir entspannen", "Ihr entspannt")
fp2.rf("refl.akk.beschweren.vermieter.02", "{s} ___ beim Vermieter über den Lärm.", "akk", "sich_beschweren", "B1", ["nachbarn"],
   "Ich beschwere", "Du beschwerst", {"3sg_m": "Der Mieter beschwert", "3sg_f": "Die Mieterin beschwert", "3pl": "Die Mieter beschweren"}, "Wir beschweren", "Ihr beschwert")
fp2.rf("refl.akk.verspaeten.bus.02", "{s} ___ leider mal wieder.", "akk", "sich_verspäten", "A2", ["urlaub", "mobilitaet", "freunde"],
   "Ich verspäte", "Du verspätest", {"3sg_m": "Der Bus verspätet", "3sg_f": "Die Bahn verspätet", "3pl": "Die Züge verspäten"}, "Wir verspäten", "Ihr verspätet")
fp2.rf("refl.dat.goennen.urlaub.02", "{s} ___ nach dem Stress einen Kurzurlaub.", "dat", "sich_gönnen", "B1", ["urlaub", "gefuehle"],
   "Ich gönne", "Du gönnst", {"3sg_m": "Der Bruder gönnt", "3sg_f": "Die Schwester gönnt", "3pl": "Die Eltern gönnen"}, "Wir gönnen", "Ihr gönnt")
fp2.rf("refl.dat.leisten.urlaub.02", "{s} ___ im Moment keinen Urlaub leisten.", "dat", "sich_leisten", "B1", ["urlaub", "geld"],
   "Ich kann", "Du kannst", {"3sg_m": "Der Student kann", "3sg_f": "Die Studentin kann", "3pl": "Die Studenten können"}, "Wir können", "Ihr könnt")
fp2.rf("refl.dat.kaufen.handy.02", "{s} ___ ein neues Handy.", "dat", "sich_kaufen", "B1", ["social_media", "einkauf"],
   "Ich kaufe", "Du kaufst", {"3sg_m": "Der Bruder kauft", "3sg_f": "Die Schwester kauft", "3pl": "Die Teenager kaufen"}, "Wir kaufen", "Ihr kauft")
fp2.rf("refl.dat.ansehen.serie.02", "{s} ___ abends eine Folge an.", "dat", "sich_ansehen", "A2", ["langeweile", "social_media"],
   "Ich sehe", "Du siehst", {"3sg_m": "Der Opa sieht", "3sg_f": "Die Oma sieht", "3pl": "Die Kinder sehen"}, "Wir sehen", "Ihr seht")
# relative pronouns
def RELL(case, id_, text, cefr, doms, reg="informal", **slots):
    pfr(id_, text, fs.RLG(case), fs.RT(case), cefr, doms, reg=reg, slots=slots)
BEL = K("ist", "ist", "ist", "sind"); VL = lambda a, b: K(a, a, a, b)
RELL("nom", "rel.nom.einziehen.02", "{ant}, ___ gestern {cl}, {be} sehr nett.", "B1", ["nachbarn", "wohnen"], ant=K("Der Nachbar", "Die Nachbarin", "Das Mädchen", "Die Nachbarn"), cl=K("eingezogen ist", "eingezogen ist", "eingezogen ist", "eingezogen sind"), be=BEL)
RELL("nom", "rel.nom.laut.02", "{ant}, ___ im Wohnzimmer {cl}, {be} schon wieder zu laut.", "B1", ["nachbarn", "wohnen"], ant=K("Der Fernseher", "Die Musikanlage", "Das Radio", "Die Lautsprecher"), cl=VL("steht", "stehen"), be=BEL)
RELL("nom", "rel.nom.kneipe.02", "{ant}, ___ gleich um die Ecke {cl}, {be} für gute Stimmung bekannt.", "B1", ["koeln", "berlin", "party"], ant=K("Der Biergarten", "Die Kneipe", "Das Brauhaus", "Die Kneipen"), cl=VL("liegt", "liegen"), be=BEL)
RELL("nom", "rel.nom.piepen.02", "{ant}, ___ ständig {cl}, {be} echt nervig.", "B1", ["social_media", "gefuehle"], ant=K("Der Wecker", "Die Klingel", "Das Handy", "Die Benachrichtigungen"), cl=VL("piept", "piepen"), be=BEL)
RELL("akk", "rel.akk.party.02", "{ant}, ___ ich auf der Party getroffen habe, {be} sehr witzig.", "B1", ["party", "freunde"], ant=K("Der Freund", "Die Freundin", "Das Geburtstagskind", "Die Gäste"), be=BEL)
RELL("akk", "rel.akk.imbiss.02", "{ant}, ___ wir am Imbiss bestellt haben, {be} richtig lecker.", "B1", ["berlin", "essen"], ant=K("Der Döner", "Die Currywurst", "Das Fischbrötchen", "Die Brezeln"), be=BEL)
RELL("akk", "rel.akk.chat.02", "{ant}, ___ ich gestern bekommen habe, {be} echt witzig.", "B1", ["social_media"], ant=K("Der Screenshot", "Die Sprachnachricht", "Das Selfie", "Die Memes"), be=BEL)
RELL("dat", "rel.dat.streit.02", "{ant}, mit ___ ich oft streite, {be} trotzdem wichtig für mich.", "B1", ["familie_streit"], ant=K("Der Bruder", "Die Schwester", "Das Kind", "Die Cousins"), be=BEL)
RELL("dat", "rel.dat.uebernachten.02", "{ant}, bei ___ wir übernachten, {v} in Köln.", "B1", ["freunde", "koeln"], ant=K("Der Freund", "Die Freundin", "Das Mädchen", "Die Freunde"), v=VL("wohnt", "wohnen"))
RELL("dat", "rel.dat.helfen.02", "{ant}, ___ ich beim Umzug helfe, {be} sehr dankbar.", "B1", ["freunde", "wohnen"], ant=K("Der Freund", "Die Freundin", "Das Mädchen", "Die Freunde"), be=BEL, reg="neutral")
RELL("gen", "rel.gen.wohnung.02", "{ant}, ___ Wohnung im Altbau liegt, {be} sehr nett.", "B2", ["nachbarn", "wohnen"], ant=K("Der Nachbar", "Die Nachbarin", "Das Mädchen", "Die Nachbarn"), be=BEL, reg="neutral")
RELL("gen", "rel.gen.handy.02", "{ant}, ___ Handy ständig klingelt, {be} oft gestresst.", "B2", ["social_media", "freunde"], ant=K("Der Freund", "Die Freundin", "Das Kind", "Die Freunde"), be=BEL)
# possessive and demonstrative pronouns
pfr("poss.nom.reise.02", "{q} – Nein, ___ {be} noch im Auto.", fs.PPG("nom", "mein"), fs.PT("nom"), "B1", ["urlaub"],
    slots={"q": K("Ist das dein Koffer?", "Ist das deine Reisetasche?", "Ist das dein Zelt?", "Sind das deine Schuhe?"), "be": K("liegt", "liegt", "liegt", "liegen")}, reg="informal")
pfr("poss.akk.handy.02", "{q} Kann ich ___ kurz nehmen?", fs.PPG("akk", "dein"), fs.PT("akk"), "B1", ["social_media"],
    slots={"q": K("Mein Schlüssel ist weg.", "Meine Karte ist weg.", "Mein Handy ist leer.", "Meine Schlüssel sind weg.")}, reg="informal")
pfr("dem.nom.lustig.02", "{q} ___ {be} echt lustig.", fs.DG("nom"), fs.DT("nom"), "B1", ["freunde"],
    slots={"q": K("Kennst du den Bruder von Lena? – Ja,", "Kennst du die Cousine von Lena? – Ja,", "Kennst du das Kind von Lena? – Ja,", "Kennst du die Freunde von Lena? – Ja,"), "be": fs.BE}, reg="informal")
pfr("dem.akk.nachbarn.02", "{q} ___ finde ich nett.", fs.DG("akk"), fs.DT("akk"), "B1", ["nachbarn"],
    slots={"q": K("Den neuen Nachbarn? –", "Die neue Nachbarin? –", "Das neue Mädchen? –", "Die neuen Nachbarn? –")}, reg="informal")
pfr("dem.dat.streit.02", "{q} Mit ___ möchte ich nicht streiten.", fs.DG("dat"), fs.DT("dat"), "B1", ["familie_streit"],
    slots={"q": K("Der Bruder ist stur.", "Die Schwester ist stur.", "Das Kind ist stur.", "Die Brüder sind stur.")}, reg="informal")
