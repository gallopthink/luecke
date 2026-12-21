import _boot
import sys; sys.path.insert(0,'.')
from domains import DOMAINS
from yamlout import sc, flow
BLOCKED = ["scheiß","scheiss","fick","wichser","hurensohn","schlampe","fotze","nutte","neger","spast","nazi","hitler","vergewalt","selbstmord","terror","koks","porno","arschloch","idiot","trottel","kacke","kotz","hure","wixer"]
CLICHE_LEMMAS = ["Bahnhof","Apfel","Oma","Opa","Hund","Katze","Banane","Tante","Onkel","Bäckerei","Wetterbericht"]
def main(out):
    L = ["# Inhaltsbereiche (Domänen), Register und Klischee-Sperren fuer die Satzgenerierung.","version: 1","","work_share_target: 0.30","","registers: [informal, neutral, formal]","","domains:"]
    for id_, t, g, w, c, wt, h in DOMAINS:
        L.append(f"  - id: {id_}")
        L.append(f"    title_de: {sc(t)}")
        L.append(f"    group: {g}")
        L.append(f"    work_related: {sc(w)}")
        L.append(f"    cefr_min: {c}")
        L.append(f"    weight: {wt}")
        L.append(f"    prompt_hint: {sc(h)}")
    L += ["","vocab_ceiling:","  A1: A1","  A2: A2","  B1: B1","  B2: B2","  C1: C1","  C2: C2","  gap_extra_levels: 1","",
          "cliche_policy:","  max_share: 0.03","  lemmas: " + flow(CLICHE_LEMMAS),"  banned_frames:"]
    for r in ["der hund beißt den mann","ich esse einen apfel","der mann liest die zeitung","die katze (sitzt|schläft) auf dem (tisch|sofa)",
              "die oma (backt|kocht) (einen|den) kuchen","das wetter ist (heute )?(schön|schlecht)","wo ist der bahnhof","ich gehe zum bahnhof",
              "der kleine hund","die schöne frau","der alte mann (sitzt|geht)","ich habe einen bruder und eine schwester","der junge liest ein buch"]:
        L.append("    - " + sc(r))
    L.append("  banned_topics: " + flow(["Wetterbericht","Bahnhofsdurchsagen","Wegbeschreibung zum Bahnhof","Bestellung beim Bäcker","Obst und Gemüse auf dem Markt als Dauerthema","Tierbeschreibungen (Hund, Katze, Pferd)","Oma und Opa als Standardfiguren","Stereotype über Nationalitäten, Geschlechter oder Berufe","Krieg, Gewalt, Sucht, Suizid, Sexualität, Parteipolitik und Religion als Streitthema"]))
    L += ["","blocked_terms:"] + ["  - " + sc(b) for b in BLOCKED]
    open(out,"w",encoding="utf-8").write("\n".join(L)+"\n")
if __name__=="__main__": main(sys.argv[1])
