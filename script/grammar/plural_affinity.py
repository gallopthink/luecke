import _boot
"""Plural naturalness (owner feedback 2026-10: "den Chefs ... denn sie haben viel Erfahrung" is odd, a boss is normally one person).
Every noun carries `plural_affinity`:
  high    naturally appears in groups (Kollegen, Kinder, Gäste, Schuhe, Unterlagen, Hausaufgaben, Augen ...): plural needs only the usual number cue
  normal  (default) plural is as natural as the singular (Bücher, Termine, Fragen, E-Mails ...)
  low     individuating roles/objects normally thought of as ONE (Chef, Arzt, Mutter, Sofa, Heizung ...): a plural gap needs an EXPLICIT plural cue
          outside the gap (numeral, quantifier such as viele/mehrere/alle/beide, see plural_cues.yaml), never only verb agreement or a pronoun.
Defaults come from the semantic class and flags (plural_only -> high, animal -> high); everything else is hand-tagged below. Lemma = noun id."""

HIGH = set("""
Kollege Kollegin Mitarbeiter Mitarbeiterin Kunde Kundin Gast Teilnehmer Teilnehmerin Praktikant Praktikantin Azubi Bewerber Bewerberin
Student Studentin Schüler Schülerin Nachbar Nachbarin Freund Freundin Kind Mensch Person Mitbewohner Mitbewohnerin Schulfreund Schulfreundin
Mieter Mieterin Mitglied Patient Patientin Tourist Touristin Pendler Pendlerin Nutzer Nutzerin Benutzer Benutzerin Follower Fan Bürger Bürgerin
Kandidat Kandidatin Arbeitnehmer Lieferant Konkurrent Entwickler Entwicklerin Teenager Influencer Influencerin Kölner Kölnerin Berliner Berlinerin
Unterlage Hausaufgabe Datum Ware Zutat Lebensmittel Gebühr Ausgabe Einnahme Überstunde Sehenswürdigkeit
Schuh Brötchen Pflanze Blume Baum Vogel Tier Insekt
Auge Ohr Bein Arm Hand Fuß Träne Schmerz Sorge Angst Hoffnung Gefühl Geschenk Gastgeschenk Hobby """.split())

LOW = set("""
Chef Chefin Geschäftsführer Geschäftsführerin Teamleiter Teamleiterin Arbeitgeber Betriebsrat Leiter Leiterin Direktor Direktorin Präsident Präsidentin
Bürgermeister Hausmeister Vermieter Vermieterin Nachfolger Nachfolgerin Gastgeber Gastgeberin Reiseleiter Reiseleiterin Trainer Trainerin Türsteher
Arzt Ärztin Hausarzt Betriebsarzt Anwalt Anwältin Psychologe Psychologin Geburtstagskind
Mutter Vater Schwiegermutter Mama Papa Oma Opa Großmutter Großvater Bruder Schwester Partner Partnerin Vertragspartner
Sofa Kühlschrank Waschmaschine Spülmaschine Heizung Kaffeemaschine Klingel
Wohnzimmer Schlafzimmer Keller Hinterhof Treppenhaus Hausflur Flur Bad Balkon Küche Kantine Personalabteilung Hausverwaltung Rathaus Fernsehturm Dom
Tagesordnung Hausordnung Wohnsitz Kopf Rücken Morgen Sommer Winter Mittagessen Abendessen Mitternacht Feierabend
""".split())

def affinity(n):
    """n: noun record (lexicon dict or parsed source dict). Returns high | normal | low."""
    i = n.get("id") or n["lemma"]
    if i in LOW: return "low"
    if i in HIGH or n.get("plural_only") or "animal" in n["sem"]: return "high"
    return "normal"
