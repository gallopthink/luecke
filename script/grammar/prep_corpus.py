"""Preposition exercises from the Tatoeba corpus -> data/prep_corpus.tsv (owner, 2026-12-17: more preposition practice from real sentences).

Run (needs spaCy + de_core_news_md, not part of the app):
  bzip2 -dc data/corpus/deu_sentences.tsv.bz2 > /tmp/deu.tsv; python3 script/grammar/prep_corpus.py /tmp/deu.tsv
The app imports the file with Content::Corpus::PrepImporter (job, source "corpus", CC BY 2.0 FR, attribution on /quellen).

The gap is the preposition and the phrase after it, exactly as in the sentence ("auf den Bus", "am Montag", "nach Berlin"); the phrase is
given as chips, the preposition is the task. Only places where the preposition is fixed by something the learner can see:
  verb_akk / verb_dat  a verb or adjective with a fixed preposition in the same sentence (warten auf, träumen von), the case of the phrase
                       matching that preposition's case, the preposition only once in the sentence
  da                   da-/wo-words (darauf, worüber) next to such a verb
  zeit_punkt           am + day / part of the day, im + month / season, um + clock time, zu + feast, in der Nacht
  zeit_dauer           seit / vor / in / für + amount of time, nach + meal or event, ab / bis + day
  ort_wo / ort_wohin / ort_woher   zu Hause / nach Hause / von zu Hause, nach + town or country, aus + town or country,
                       zum / beim / vom + place noun, in / an / auf + article + place noun (dative: wo, accusative: wohin), aus + place
Each line: tatoeba id, kind, text before, preposition, phrase words, text after, case of the phrase, alternative answer (or empty).
"""
import sys, re, random, collections
import spacy

NAME_BLOCK = re.compile(r"\b(Tom|Maria|Mary|John|Boston|Marika|Mujo)\b")
BAD = re.compile(r"[0-9\"„“«»()\[\]:;–—…/]|[A-Za-zäöüß]['’]")
CAP = 2500

A, D = "akk", "dat"
VERB_PREP = {  # lemma -> {preposition: case}
    "warten": {"auf": A}, "freuen": {"auf": A, "über": A}, "achten": {"auf": A}, "aufpassen": {"auf": A}, "antworten": {"auf": A},
    "reagieren": {"auf": A}, "verlassen": {"auf": A}, "vorbereiten": {"auf": A}, "hoffen": {"auf": A}, "konzentrieren": {"auf": A},
    "verzichten": {"auf": A}, "denken": {"an": A}, "erinnern": {"an": A}, "glauben": {"an": A}, "gewöhnen": {"an": A}, "wenden": {"an": A},
    "sprechen": {"über": A, "mit": D}, "reden": {"über": A, "mit": D}, "ärgern": {"über": A}, "beschweren": {"über": A, "bei": D},
    "nachdenken": {"über": A}, "lachen": {"über": A}, "diskutieren": {"über": A}, "informieren": {"über": A}, "wundern": {"über": A},
    "aufregen": {"über": A}, "unterhalten": {"über": A}, "interessieren": {"für": A}, "bedanken": {"für": A, "bei": D},
    "entschuldigen": {"für": A, "bei": D}, "entscheiden": {"für": A}, "einsetzen": {"für": A}, "danken": {"für": A}, "sorgen": {"für": A},
    "kümmern": {"um": A}, "bitten": {"um": A}, "bewerben": {"um": A, "bei": D}, "streiten": {"über": A, "mit": D},
    "träumen": {"von": D}, "abhängen": {"von": D}, "erzählen": {"von": D}, "verabschieden": {"von": D}, "halten": {"von": D},
    "erholen": {"von": D}, "teilnehmen": {"an": D}, "leiden": {"an": D, "unter": D}, "arbeiten": {"an": D}, "sterben": {"an": D},
    "zweifeln": {"an": D}, "fragen": {"nach": D}, "suchen": {"nach": D}, "riechen": {"nach": D}, "schmecken": {"nach": D},
    "sehnen": {"nach": D}, "fürchten": {"vor": D}, "warnen": {"vor": D}, "schützen": {"vor": D}, "fliehen": {"vor": D},
    "telefonieren": {"mit": D}, "anfangen": {"mit": D}, "aufhören": {"mit": D}, "beginnen": {"mit": D}, "treffen": {"mit": D},
    "rechnen": {"mit": D}, "vergleichen": {"mit": D}, "helfen": {"bei": D}, "gratulieren": {"zu": D}, "einladen": {"zu": D},
    "gehören": {"zu": D}, "passen": {"zu": D}, "raten": {"zu": D}, "bestehen": {"aus": D}, "verlieben": {"in": A},
}
ADJ_PREP = {"stolz": {"auf": A}, "neidisch": {"auf": A}, "böse": {"auf": A}, "gespannt": {"auf": A}, "zufrieden": {"mit": D},
            "verheiratet": {"mit": D}, "fertig": {"mit": D}, "verliebt": {"in": A}, "interessiert": {"an": D}, "abhängig": {"von": D},
            "überzeugt": {"von": D}, "verantwortlich": {"für": A}, "bekannt": {"für": A}, "typisch": {"für": A}, "froh": {"über": A}}
DA_PREP = {"auf", "an", "über", "für", "um", "von", "mit", "nach", "vor", "zu", "bei", "aus", "in"}

WEEKDAYS = {"Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag", "Wochenende"}
DAYPARTS = {"Morgen", "Vormittag", "Mittag", "Nachmittag", "Abend"}
MONTHS = {"Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"}
SEASONS = {"Frühling", "Sommer", "Herbst", "Winter"}
FEASTS = {"Weihnachten", "Ostern", "Silvester", "Neujahr", "Pfingsten"}
UNITS = {"Jahr", "Jahren", "Jahre", "Monat", "Monaten", "Monate", "Woche", "Wochen", "Tag", "Tagen", "Tage", "Stunde", "Stunden",
         "Minute", "Minuten", "Sekunden", "Jahrzehnten", "Jahrhunderten"}
AMOUNTS = {"ein", "einem", "einer", "eine", "einen", "zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn", "elf",
           "zwölf", "zwanzig", "dreißig", "vierzig", "fünfzig", "hundert", "wenigen", "ein paar", "einigen", "vielen", "mehreren", "zehn"}
CLOCK = {"eins", "zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn", "elf", "zwölf", "Mitternacht"}
EVENTS = {"Essen", "Frühstück", "Mittagessen", "Abendessen", "Unterricht", "Urlaub", "Film", "Konzert", "Arbeit", "Schule", "Krieg",
          "Spiel", "Party", "Training", "Studium", "Prüfung"}
PLACES = {"Arzt", "Ärztin", "Zahnarzt", "Bahnhof", "Bäcker", "Friseur", "Supermarkt", "Flughafen", "Strand", "Meer", "Kino", "Theater",
          "Büro", "Schule", "Universität", "Stadt", "Bank", "Post", "Apotheke", "Krankenhaus", "Park", "Garten", "Küche", "Keller",
          "Restaurant", "Café", "Bibliothek", "Museum", "Kirche", "Markt", "Party", "Arbeit", "Bett", "Zimmer", "Wohnzimmer",
          "Badezimmer", "Bad", "Berg", "Berge", "Land", "Dorf", "Hotel", "Zoo", "Wald", "See", "Fluss", "Konzert", "Fest", "Hochzeit",
          "Kindergarten", "Kita", "Laden", "Geschäft", "Haltestelle", "Bushaltestelle", "Ecke", "Tisch", "Sofa", "Straße", "Balkon",
          "Dach", "Insel", "Ausland", "Polizei", "Firma", "Kneipe", "Bar", "Disco", "Club", "Fitnessstudio", "Schwimmbad", "Spielplatz"}
PERSONS = {"Mutter", "Vater", "Eltern", "Oma", "Opa", "Großmutter", "Großvater", "Freund", "Freundin", "Freunden", "Schwester",
           "Bruder", "Tante", "Onkel", "Nachbarn", "Nachbarin", "Kollegen", "Kollegin", "Chef", "Chefin"}
CONTRACT = {"am": ("an", "dem"), "im": ("in", "dem"), "zum": ("zu", "dem"), "zur": ("zu", "der"), "beim": ("bei", "dem"),
            "vom": ("von", "dem"), "ins": ("in", "das"), "ans": ("an", "das"), "aufs": ("auf", "das")}
NP_TAGS = {"ART", "PPOSAT", "PDAT", "PIAT", "PIDAT", "ADJA", "CARD", "NN", "NE", "PPER", "PRF", "ADV"}


def phrase_after(toks, i, maxlen=4):
    """the phrase after the preposition at i: determiners/adjectives/numbers up to the noun or pronoun"""
    out = []
    for t in toks[i + 1:i + 1 + maxlen]:
        if t.tag_ not in NP_TAGS or not t.is_alpha:
            break
        out.append(t)
        if t.tag_ in {"NN", "NE", "PPER", "PRF"}:
            return out
        if t.tag_ == "ADV" and len(out) == 1 and t.lower_ in {"langem", "kurzem", "morgen", "heute", "jetzt", "gestern"}:
            return out
    return None


def case_of(phrase):
    for t in reversed(phrase):
        c = t.morph.get("Case")
        if c:
            return {"Acc": A, "Dat": D, "Gen": "gen", "Nom": "nom"}[c[0]]
    return None


def lemmas_with_particles(toks):
    """verb lemmas, with a separated particle joined back (nimmt ... teil -> teilnehmen)"""
    particles = [t.lower_ for t in toks if t.tag_ == "PTKVZ"]
    out = set()
    for t in toks:
        if t.tag_.startswith("V"):
            out.add(t.lemma_)
            for p in particles:
                out.add(p + t.lemma_)
    return out


def classify(doc):
    toks = list(doc)
    if toks[-1].text not in {".", "!", "?"} or any(t.text in {".", "!", "?"} for t in toks[:-1]):
        return []
    if any(t.is_alpha and t.is_oov for t in toks):
        return []
    hits = []
    verbs = lemmas_with_particles(toks)
    adjs = {t.lemma_ for t in toks if t.tag_ in {"ADJD", "ADJA", "VVPP"}} | {t.lower_ for t in toks if t.tag_ in {"ADJD", "VVPP"}}
    preps = collections.Counter(t.lower_ for t in toks if t.tag_ in {"APPR", "APPRART"})
    governed = {}
    for v in verbs:
        governed.update(VERB_PREP.get(v, {}))
    for a in adjs:
        governed.update(ADJ_PREP.get(a, {}))
    for i, t in enumerate(toks):
        low = t.lower_
        # da- and wo-words
        if t.tag_ in {"PROAV", "PWAV"} and re.fullmatch(r"(da|wo)r?(auf|an|über|für|um|von|mit|nach|vor|zu|bei|aus|in)", low):
            base = re.sub(r"\A(da|wo)r?", "", low)
            if base in governed and not any(x.tag_ == "NE" for x in toks):
                hits.append(("da", i, i + 1, low, [], "", ""))
            continue
        if t.tag_ not in {"APPR", "APPRART"} or preps[low] > 1:
            continue
        ph = phrase_after(toks, i)
        if not ph:
            continue
        words = [x.text for x in ph]
        head = ph[-1].text
        c = case_of(ph)
        base = CONTRACT.get(low, (low, None))[0]
        alt = ""
        if low in CONTRACT and len(ph) >= 1 and ph[0].tag_ not in {"ART", "PPOSAT"}:
            alt = f"{CONTRACT[low][0]} {CONTRACT[low][1]} " + " ".join(words)
        kind = None
        # time
        if low == "am" and len(ph) == 1 and head in WEEKDAYS | DAYPARTS:
            kind = "zeit_punkt"
            alt = ""  # "an dem Montag" is not what anyone says
        elif low == "im" and len(ph) == 1 and head in MONTHS | SEASONS:
            kind, alt = "zeit_punkt", ""
        elif low == "um" and (words[0] in CLOCK or (words[0] == "halb" and len(words) >= 2)) and len(ph) <= 3:
            kind = "zeit_punkt"
        elif low == "zu" and len(ph) == 1 and head in FEASTS:
            kind = "zeit_punkt"
        elif low == "in" and [w.lower() for w in words] == ["der", "nacht"]:
            kind = "zeit_punkt"
        elif low in {"seit", "vor", "in", "für"} and head in UNITS and words[0].lower() in AMOUNTS | {"jahren", "monaten", "wochen", "tagen", "stunden"}:
            kind = "zeit_dauer"
        elif low in {"seit", "vor"} and len(ph) == 1 and head.lower() in {"langem", "kurzem"}:
            kind = "zeit_dauer"
        elif low in {"ab", "bis"} and len(ph) == 1 and (head in WEEKDAYS or head.lower() in {"morgen", "heute", "jetzt"}):
            kind = "zeit_dauer"
        elif low == "nach" and len(ph) == 2 and ph[0].tag_ == "ART" and head in EVENTS:
            kind = "zeit_dauer"
        # place
        elif low == "zu" and words == ["Hause"]:
            kind = "ort_wo"
        elif low == "nach" and words == ["Hause"]:
            kind = "ort_wohin"
        elif low == "von" and [w.lower() for w in words[:1]] == ["zu"]:
            continue
        elif low == "nach" and len(ph) == 1 and ph[0].tag_ == "NE":
            kind = "ort_wohin"
        elif low == "aus" and len(ph) == 1 and ph[0].tag_ == "NE":
            kind = "ort_woher"
        elif low == "in" and len(ph) == 1 and ph[0].tag_ == "NE":
            kind = "ort_wo"
        elif low in {"zum", "zur"} and head in PLACES:
            kind = "ort_wohin"
        elif low == "beim" and head in PLACES:
            kind = "ort_wo"
        elif low == "vom" and head in PLACES:
            kind = "ort_woher"
        elif base in {"in", "an", "auf"} and head in PLACES and c in {A, D}:
            kind = "ort_wo" if c == D else "ort_wohin"
        elif low == "aus" and head in PLACES and c == D:
            kind = "ort_woher"
        elif base in governed and c == governed[base]:
            kind = "verb_akk" if c == A else "verb_dat"  # a verb or adjective that fixes this preposition wins over the place reading
        elif low == "bei" and (head in PERSONS or ph[0].tag_ in {"PPER", "PRF"}) and c == D:
            kind = "ort_wo"
        elif low == "zu" and (head in PERSONS or (len(ph) == 1 and ph[0].tag_ in {"PPER", "PRF"})) and c == D:
            kind = "ort_wohin"
        # verb + preposition
        if kind is None and base in governed and c == governed[base]:
            kind = "verb_akk" if c == A else "verb_dat"
        if kind is None:
            continue
        if kind.startswith("ort") or kind.startswith("zeit"):
            if any(x.tag_ == "NE" for x in toks if x not in ph):
                continue
        elif any(x.tag_ == "NE" for x in toks):
            continue
        hits.append((kind, i, i + 1 + len(ph), t.text, words, c or "", alt))
    return hits


def main(paths):
    nlp = spacy.load("de_core_news_md", disable=["ner", "parser"])
    rows = []
    for p in paths:
        for line in open(p, encoding="utf-8"):
            parts = line.rstrip("\n").split("\t")
            if len(parts) < 2:
                continue
            sid, text = parts[0], (parts[2] if len(parts) >= 3 and parts[1] == "deu" else parts[1])
            n = len(text.split())
            if not (4 <= n <= 14) or BAD.search(text) or NAME_BLOCK.search(text) or text[-1] not in ".!?":
                continue
            rows.append((sid, text))
    print("candidates", len(rows), file=sys.stderr)
    out = collections.defaultdict(list)
    seen = set()
    for (sid, text), doc in zip(rows, nlp.pipe((t for _, t in rows), batch_size=2000)):
        for kind, s, e, prep, words, case, alt in classify(doc)[:1]:  # one gap per sentence
            toks = list(doc)
            idx_b = toks[s].idx
            idx_a = toks[e - 1].idx + len(toks[e - 1].text)
            before, after = text[:idx_b].rstrip(), text[idx_a:]
            if not before:  # the gap opens the sentence: the capital letter would give the word away
                continue
            key = (kind, prep.lower(), " ".join(words).lower(), before.lower()[-20:])
            if key in seen:
                continue
            seen.add(key)
            out[kind].append((sid, kind, before, prep, " ".join(words), after, case, alt))
    rng = random.Random(3)
    lines = []
    for kind, items in sorted(out.items()):
        rng.shuffle(items)
        print(kind, len(items), file=sys.stderr)
        lines += ["\t".join(x) for x in items[:CAP]]
    with open("data/prep_corpus.tsv", "w", encoding="utf-8") as f:
        f.write("# tatoeba_id\tkind\tbefore\tpreposition\tphrase\tafter\tcase\talternative  (script/grammar/prep_corpus.py; Tatoeba, CC BY 2.0 FR)\n")
        f.write("\n".join(lines) + "\n")
    print("written", len(lines), file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv[1:])
