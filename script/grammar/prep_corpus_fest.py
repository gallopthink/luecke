"""Prepositions with a fixed case, and the two-way prepositions beyond in/an/auf -> data/prep_corpus_fest.tsv
(owner, 2026-12-20: "why am I not seeing more exotic prepositions" -> "(A) yes": the pool had no sentence with wegen, trotz, während,
gemäß, gegenüber, ohne, durch, gegen, neben, zwischen, statt or außer).

Run (needs spaCy + de_core_news_md, not part of the app):
  bzip2 -dc data/corpus/deu_sentences.tsv.bz2 > /tmp/deu.tsv; python3 script/grammar/prep_corpus_fest.py /tmp/deu.tsv

Same line format as data/prep_corpus.tsv (Content::Corpus::PrepImporter reads both). Kinds:
  fest_akk / fest_dat / fest_gen   a preposition that always takes this case (durch, ohne, gegen / aus, bei, mit, gegenüber, außer /
                                   wegen, trotz, während, statt, innerhalb, außerhalb); the phrase's case must match. Not when a verb or
                                   adjective in the sentence fixes the preposition (that is verb_akk / verb_dat).
  ort_wo / ort_wohin               hinter, neben, zwischen, unter, über, vor with a verb of position (liegen, stehen, …) + Dativ or a verb
                                   of movement (legen, stellen, gehen, …) + Akkusativ
"""
import sys, re, random, collections
import spacy
sys.path.insert(0, "script/grammar")
from prep_corpus import (NAME_BLOCK, BAD, A, D, VERB_PREP, ADJ_PREP, phrase_after, case_of, lemmas_with_particles, CONTRACT, UNITS,
                         WEEKDAYS, DAYPARTS, MONTHS, SEASONS, FEASTS, EVENTS)
TIME = UNITS | WEEKDAYS | DAYPARTS | MONTHS | SEASONS | FEASTS | EVENTS | {"Zeit", "Uhr", "Jahrhundert", "Moment", "Augenblick"}

G = "gen"
FIXED = {"durch": A, "für": A, "gegen": A, "ohne": A, "um": A,
         "aus": D, "bei": D, "mit": D, "nach": D, "seit": D, "von": D, "zu": D, "gegenüber": D, "außer": D,
         "wegen": G, "trotz": G, "während": G, "statt": G, "anstatt": G, "innerhalb": G, "außerhalb": G, "aufgrund": G}
# the common ones are everywhere already: fewer of them, every rare one
CAP = {"für": 120, "mit": 120, "aus": 80, "bei": 80, "nach": 60, "von": 80, "zu": 60, "um": 40, "seit": 40}
DEFAULT_CAP = 400
# "Angst vor", "sich verstecken vor", "sicher vor": vor is no place there (owner, 2026-12-31: "what is vor for")
FEAR = re.compile(r"versteck|schütz|flieh|floh|rett|warn|Angst|fürcht|Respekt|sicher|Ruhe vor", re.I)
TWO_WAY = {"hinter", "neben", "zwischen", "unter", "über", "vor"}
STATIC = {"liegen", "stehen", "sitzen", "hängen", "sein", "wohnen", "warten", "bleiben", "schlafen", "parken", "arbeiten", "spielen",
          "befinden", "leben", "halten", "landen", "sterben", "essen", "treffen"}
MOTION = {"legen", "stellen", "setzen", "hängen", "gehen", "fahren", "laufen", "kommen", "fallen", "springen", "werfen", "bringen",
          "stecken", "schieben", "ziehen", "fliegen", "kriechen", "rollen", "schauen", "gucken", "blicken", "klettern", "schwimmen", "rennen"}
VISIBLE = {"ART", "PPOSAT", "PDAT", "PIAT", "PIDAT", "PPER", "PRF", "ADJA"}  # the case can be seen in the phrase


def classify(doc):
    toks = list(doc)
    if toks[-1].text not in {".", "!", "?"} or any(t.text in {".", "!", "?"} for t in toks[:-1]):
        return []
    if any(t.is_alpha and t.is_oov for t in toks) or any(t.tag_ == "NE" for t in toks):
        return []
    verbs = lemmas_with_particles(toks)
    adjs = {t.lemma_ for t in toks if t.tag_ in {"ADJD", "ADJA", "VVPP"}} | {t.lower_ for t in toks if t.tag_ in {"ADJD", "VVPP"}}
    governed = {}
    for v in verbs:
        governed.update(VERB_PREP.get(v, {}))
    for a in adjs:
        governed.update(ADJ_PREP.get(a, {}))
    preps = collections.Counter(t.lower_ for t in toks if t.tag_ in {"APPR", "APPRART"})
    hits = []
    for i, t in enumerate(toks):
        low = t.lower_
        if t.tag_ not in {"APPR", "APPRART"} or preps[low] > 1:
            continue
        base = CONTRACT.get(low, (low, None))[0]
        if base in governed:
            continue
        ph = phrase_after(toks, i)
        if not ph or ph[0].tag_ not in VISIBLE and low not in CONTRACT:
            continue
        c = case_of(ph)
        words = [x.text for x in ph]
        kind = None
        if base in FIXED and c == FIXED[base]:
            kind = "fest_" + c
        elif base in TWO_WAY and c in {A, D} and words[-1] not in TIME and not FEAR.search(doc.text):  # "vor einer Woche" is time, not place
            if c == D and verbs & STATIC and not verbs & MOTION:
                kind = "ort_wo"
            elif c == A and verbs & MOTION and not verbs & STATIC:
                kind = "ort_wohin"
        if kind:
            hits.append((kind, base, i, i + 1 + len(ph), t.text, words, c))
    return hits


def main(paths):
    pat = re.compile(r"\b(" + "|".join(sorted(set(FIXED) | TWO_WAY | {"zum", "zur", "beim", "vom"})) + r")\b", re.I)
    nlp = spacy.load("de_core_news_md", disable=["ner", "parser"])
    rows = []
    for p in paths:
        for line in open(p, encoding="utf-8"):
            parts = line.rstrip("\n").split("\t")
            if len(parts) < 2:
                continue
            sid, text = parts[0], (parts[2] if len(parts) >= 3 and parts[1] == "deu" else parts[1])
            n = len(text.split())
            if not (4 <= n <= 14) or BAD.search(text) or NAME_BLOCK.search(text) or text[-1] not in ".!?" or not pat.search(text):
                continue
            rows.append((sid, text))
    print("candidates", len(rows), file=sys.stderr)
    out = collections.defaultdict(list)
    seen = set()
    for (sid, text), doc in zip(rows, nlp.pipe((t for _, t in rows), batch_size=2000)):
        for kind, base, s, e, prep, words, case in classify(doc)[:1]:
            toks = list(doc)
            before, after = text[:toks[s].idx].rstrip(), text[toks[e - 1].idx + len(toks[e - 1].text):]
            if not before:
                continue
            key = (prep.lower(), " ".join(words).lower(), before.lower()[-20:])
            if key in seen:
                continue
            seen.add(key)
            out[base].append((sid, kind, before, prep, " ".join(words), after, case, ""))
    rng = random.Random(5)
    lines = []
    for base, items in sorted(out.items()):
        rng.shuffle(items)
        keep = items[:CAP.get(base, DEFAULT_CAP)]
        print(base, len(items), "->", len(keep), collections.Counter(x[1] for x in keep), file=sys.stderr)
        lines += ["\t".join(x) for x in keep]
    with open("data/prep_corpus_fest.tsv", "w", encoding="utf-8") as f:
        f.write("# tatoeba_id\tkind\tbefore\tpreposition\tphrase\tafter\tcase\talternative  (script/grammar/prep_corpus_fest.py; Tatoeba, CC BY 2.0 FR)\n")
        f.write("\n".join(lines) + "\n")
    print("written", len(lines), file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv[1:])
