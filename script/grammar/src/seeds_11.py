from seedlib import *
SUBJ = C("subjekt", "Das Subjekt steht im Nominativ.")
GA = C("genitivattribut", "Das Genitivattribut (Besitzer) steht im Genitiv.")
def REL_T(case, extra=""):
    t = {"nom": "Das Relativpronomen ist hier Subjekt im Relativsatz: Nominativ.", "akk": "Das Relativpronomen ist hier Objekt im Relativsatz: Akkusativ.",
         "dat": "Im Relativsatz steht hier der Dativ.", "gen": "Das Relativpronomen zeigt den Besitzer: Genitiv."}[case]
    return C("relativsatz", t + (" " + extra if extra else ""))
def DEM_T(case):
    t = {"nom": "Das Pronomen steht für das Bezugswort und ist Subjekt: Nominativ.", "akk": "Das Pronomen steht für das Bezugswort und ist Objekt: Akkusativ.",
         "dat": "Nach der Präposition steht der Dativ.", "gen": "Das Pronomen zeigt den Besitzer: Genitiv."}[case]
    return C("demonstrativ", t)
POSS_T = lambda t: C("possessivpronomen", t)
# ===== Homeoffice, Feedback
S("Im Homeoffice brauche ich ___ .", NP("akk","sg","indef",["gut"],"Internetverbindung"), "eine gute Internetverbindung", V("brauchen"), "B1", "arbeit_homeoffice", p="adj")
S("Für die Videokonferenz prüfe ich ___ noch einmal.", NP("akk","sg","def",[],"Kamera"), "die Kamera", V("prüfen"), "B1", "arbeit_homeoffice")
S("Die Teamleiterin schickt ___ den Link zur Videokonferenz.", NP("dat","pl","def",["neu"],"Mitarbeiter"), "den neuen Mitarbeitern", V("schicken"), "B1", "arbeit_homeoffice", p="noun")
S("Trotz ___ arbeitet das Team gern zu Hause.", NP("gen","sg","indef",["langsam"],"Internetverbindung"), "einer langsamen Internetverbindung", P("trotz"), "B2", "arbeit_homeoffice", p="adj")
S("Der Chef lobt ___ für die gute Arbeit.", NP("akk","sg","def",["neu"],"Kollegin"), "die neue Kollegin", C("loben","Bei „loben“ steht das Objekt im Akkusativ."), "B1", "arbeit_feedback", p="adj")
S("Im Homeoffice arbeite ich mit ___ .", NP("dat","sg","poss:mein",["groß"],"Bildschirm"), "meinem großen Bildschirm", P("mit"), "B1", "arbeit_homeoffice", p="adj")
S("Wir treffen ___ morgen online.", REFL("1pl","akk"), "uns", V("sich_treffen"), "A2", "arbeit_homeoffice", p="pron")
S("Ich kümmere ___ um die Technik.", REFL("1sg","akk"), "mich", V("sich_kümmern"), "B1", "arbeit_homeoffice", p="pron")
S("Im Mitarbeitergespräch gibt der Chef ___ ehrliches Feedback.", NP("dat","sg","def",[],"Mitarbeiterin"), "der Mitarbeiterin", V("geben"), "B2", "arbeit_feedback")
S("Ich danke ___ für das konstruktive Feedback.", NP("dat","sg","poss:mein",[],"Team"), "meinem Team", V("danken"), "B2", "arbeit_feedback")
S("Die Rückmeldung ___ hat mir sehr geholfen.", NP("gen","sg","def",[],"Chefin"), "der Chefin", GA, "B1", "arbeit_feedback")
S("Mit ___ motiviert man das ganze Team.", NP("dat","sg","none",["ehrlich"],"Lob"), "ehrlichem Lob", P("mit"), "B2", "arbeit_feedback", p="adj")

# ===== Nachhaltigkeit, Umwelt
S("Unsere Firma investiert in ___ .", NP("akk","sg","indef",["modern"],"Solaranlage"), "eine moderne Solaranlage", C("investieren","Nach „investieren in“ steht der Akkusativ."), "B2", "arbeit_nachhaltigkeit", p="adj")
S("Mit ___ spart die Firma viel Energie.", NP("dat","sg","indef",["modern"],"Heizung"), "einer modernen Heizung", P("mit"), "B2", "arbeit_nachhaltigkeit", p="adj")
S("Die Firma stellt ___ eine Ladestation zur Verfügung.", NP("dat","pl","def",[],"Mitarbeiter"), "den Mitarbeitern", C("zur_verfuegung_stellen","Die Person, die etwas bekommt, steht im Dativ."), "B2", "arbeit_nachhaltigkeit", p="noun")
S("Die Folgen ___ sind überall spürbar.", NP("gen","sg","def",[],"Klimawandel"), "des Klimawandels", GA, "C1", "umwelt", p="noun")
S("Wegen ___ bleiben viele Menschen zu Hause.", NP("gen","sg","def",[],"Hitze"), "der Hitze", P("wegen"), "B2", "umwelt")
S("Ich trenne ___ jeden Tag.", NP("akk","sg","def",[],"Müll"), "den Müll", C("trennen","Das Objekt von „trennen“ steht im Akkusativ."), "B1", "umwelt")
S("Wir sprechen über ___ .", NP("akk","sg","def",[],"Klimawandel"), "den Klimawandel", C("sprechen_ueber","Nach „sprechen über“ steht der Akkusativ."), "B1", "umwelt")
# ===== Einkauf, Handel
S("Ich bezahle ___ an der Kasse.", NP("akk","sg","def",["neu"],"Mantel"), "den neuen Mantel", C("bezahlen","Das Objekt von „bezahlen“ steht im Akkusativ."), "A2", "einkauf", p="adj")
S("Die Verkäuferin gibt ___ einen Rabatt.", NP("dat","sg","def",[],"Kundin"), "der Kundin", V("geben"), "B1", "einkauf")
S("Das Angebot ___ gilt nur diese Woche.", NP("gen","sg","def",[],"Filiale"), "der Filiale", GA, "B1", "handel")
S("Der Händler verkauft ___ .", NP("akk","pl","none",["frisch"],"Produkt"), "frische Produkte", V("verkaufen"), "B1", "handel", p="adj")
S("Der Lieferant schickt ___ die Rechnung.", NP("dat","sg","def",[],"Händlerin"), "der Händlerin", V("schicken"), "B1", "handel")
S("Das Sortiment ___ ist sehr groß.", NP("gen","sg","def",[],"Filiale"), "der Filiale", GA, "B2", "handel")
# ===== Geld, Finanzen
S("Die Bank bietet ___ einen günstigen Kredit an.", NP("dat","sg","def",[],"Kunde"), "dem Kunden", V("anbieten"), "B1", "geld", p="noun")
S("Ich fülle ___ am Wochenende aus.", NP("akk","sg","def",[],"Steuererklärung"), "die Steuererklärung", V("ausfüllen"), "B2", "geld")
S("Wegen ___ steigen die Preise.", NP("gen","sg","indef",["hoch"],"Nachfrage"), "einer hohen Nachfrage", P("wegen"), "B2", "handel", p="adj")
S("Der Gewinn ___ ist deutlich gestiegen.", NP("gen","sg","def",[],"Unternehmen"), "des Unternehmens", GA, "B2", "arbeit_finanzen", p="noun")
S("Die Geschäftsführerin erklärt ___ die Bilanz.", NP("dat","sg","def",[],"Betriebsrat"), "dem Betriebsrat", V("erklären"), "C1", "arbeit_finanzen")
S("Wir sparen Geld durch ___ .", NP("akk","pl","none",["niedrig"],"Ausgabe"), "niedrige Ausgaben", P("durch"), "B2", "arbeit_finanzen", p="adj")
S("Das Unternehmen kündigt ___ eine Gehaltserhöhung an.", NP("dat","pl","def",[],"Mitarbeiter"), "den Mitarbeitern", C("ankündigen","Die Person, die etwas erfährt, steht im Dativ."), "B2", "arbeit_finanzen", p="noun")
# ===== Bewerbung, Recht
S("Die Personalabteilung lädt ___ zum Vorstellungsgespräch ein.", NP("akk","sg","def",["jung"],"Bewerberin"), "die junge Bewerberin", V("einladen"), "B1", "arbeit_bewerbung", p="adj")
S("Ich bewerbe mich bei ___ .", NP("dat","sg","indef",["groß"],"Unternehmen"), "einem großen Unternehmen", P("bei"), "B1", "arbeit_bewerbung", p="adj")
S("Mit ___ überzeugt man die Personalabteilung.", NP("dat","sg","indef",["übersichtlich"],"Lebenslauf"), "einem übersichtlichen Lebenslauf", P("mit"), "B2", "arbeit_bewerbung", p="adj")
S("Der Arbeitgeber schickt ___ den Vertrag.", NP("dat","sg","def",["neu"],"Mitarbeiter"), "dem neuen Mitarbeiter", V("schicken"), "B1", "arbeit_bewerbung", p="adj")

# ===== Recht, Gesundheit
S("Der Anwalt erklärt ___ die Klausel.", NP("dat","sg","def",[],"Vertragspartner"), "dem Vertragspartner", V("erklären"), "B2", "arbeit_recht")
S("Der Betriebsrat stimmt ___ zu.", NP("dat","sg","indef",["neu"],"Arbeitsvertrag"), "einem neuen Arbeitsvertrag", V("zustimmen"), "B2", "arbeit_recht", p="adj")
S("Am Ende ___ entscheidet die Chefin.", NP("gen","sg","def",[],"Probezeit"), "der Probezeit", GA, "B2", "arbeit_recht")
S("Die Frist ___ endet am Freitag.", NP("gen","sg","def",[],"Kündigung"), "der Kündigung", GA, "B2", "arbeit_recht")
S("Der Betriebsarzt untersucht ___ .", NP("akk","sg","def",[],"Patient"), "den Patienten", C("untersuchen","Das Objekt von „untersuchen“ steht im Akkusativ."), "B2", "arbeit_gesundheit")
S("Gegen ___ hilft eine kurze Pause.", NP("akk","sg","none",["stark"],"Stress"), "starken Stress", P("gegen"), "B2", "arbeit_gesundheit", p="adj")
S("Wegen ___ nimmt sie eine Auszeit.", NP("gen","sg","def",["hoch"],"Arbeitsbelastung"), "der hohen Arbeitsbelastung", P("wegen"), "C1", "arbeit_gesundheit", p="adj")
S("Während ___ gehe ich kurz an die frische Luft.", NP("gen","sg","def",[],"Pause"), "der Pause", P("während"), "B1", "arbeit_gesundheit")
# ===== Stadt, Behörde
S("Die Stadt baut ___ am Fluss.", NP("akk","sg","indef",["neu"],"Radweg"), "einen neuen Radweg", C("bauen","Das Objekt von „bauen“ steht im Akkusativ."), "B1", "stadt", p="adj")
S("Der Bürgermeister dankt ___ für die Hilfe.", NP("dat","pl","def",[],"Nachbar"), "den Nachbarn", V("danken"), "B1", "stadt", p="noun")
S("Wegen ___ ist die Innenstadt gesperrt.", NP("gen","sg","indef",["groß"],"Baustelle"), "einer großen Baustelle", P("wegen"), "B2", "stadt", p="adj")
S("Wir wohnen in ___ .", NP("dat","sg","indef",["ruhig"],"Viertel"), "einem ruhigen Viertel", P("in","wo"), "B1", "stadt", p="adj")
S("Der Bus hält vor ___ .", NP("dat","sg","def",[],"Rathaus"), "dem Rathaus", P("vor","wo"), "B1", "stadt")
S("Wir fahren in ___ .", NP("akk","sg","def",[],"Innenstadt"), "die Innenstadt", P("in","wohin"), "B1", "stadt")
S("Ich zeige ___ meinen Ausweis.", NP("dat","sg","def",[],"Sachbearbeiterin"), "der Sachbearbeiterin", V("zeigen"), "B2", "behoerde")
S("Die Behörde schickt ___ den Bescheid.", NP("dat","sg","def",[],"Bürgerin"), "der Bürgerin", V("schicken"), "B2", "behoerde")
S("Ich beantrage ___ .", NP("akk","sg","indef",["neu"],"Reisepass"), "einen neuen Reisepass", V("beantragen"), "B2", "behoerde", p="adj")
S("Mit ___ darf er hier arbeiten.", NP("dat","sg","indef",["befristet"],"Aufenthaltstitel"), "einem befristeten Aufenthaltstitel", P("mit"), "C1", "behoerde", p="adj")
# ===== Wissenschaft, Medien, Tech, Gesellschaft
S("Die Ergebnisse ___ überraschen alle.", NP("gen","sg","def",[],"Studie"), "der Studie", GA, "B2", "wissenschaft")
S("Mit ___ prüft das Team die Hypothese.", NP("dat","sg","indef",["neu"],"Experiment"), "einem neuen Experiment", P("mit"), "C1", "wissenschaft", p="adj")
S("Die Journalistin schreibt ___ über das Thema.", NP("akk","sg","indef",["lang"],"Artikel"), "einen langen Artikel", V("schreiben"), "B2", "medien", p="adj")
S("Ich folge ___ auf der Plattform.", NP("dat","sg","def",[],"Influencer"), "dem Influencer", V("folgen"), "B2", "medien")
S("Wir sehen ___ gemeinsam.", NP("akk","sg","def",["neu"],"Serie"), "die neue Serie", V("sehen"), "A2", "medien", p="adj")
S("Der Support hilft ___ bei dem Problem.", NP("dat","sg","def",[],"Benutzer"), "dem Benutzer", V("helfen"), "B1", "tech")
S("Ich speichere die Datei in ___ .", NP("dat","sg","def",[],"Cloud"), "der Cloud", P("in","wo"), "B1", "tech")
S("Wegen ___ startet der Computer nicht.", NP("gen","sg","indef",[],"Fehlermeldung"), "einer Fehlermeldung", P("wegen"), "B2", "tech")
S("Die Regierung hört ___ zu.", NP("dat","pl","def",[],"Bürger"), "den Bürgern", V("zuhören"), "B1", "gesellschaft", p="noun")
S("Viele Menschen demonstrieren für ___ .", NP("akk","pl","none",["gerecht"],"Lohn"), "gerechte Löhne", P("für"), "B2", "gesellschaft", p="adj")
