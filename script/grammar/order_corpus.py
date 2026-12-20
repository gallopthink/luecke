"""Word-order exercises from the Tatoeba corpus -> data/order_corpus.tsv (owner, 2026-12-17: "240 is too little, pull more from the corpus").

Run (needs spaCy + de_core_news_md, not part of the app):  bzip2 -dc data/corpus/deu_sentences.tsv.bz2 > /tmp/deu.tsv; python3 script/grammar/order_corpus.py /tmp/deu.tsv
The app imports the file with Content::Corpus::OrderImporter (job, source "corpus", CC BY 2.0 FR, attribution on /quellen).

Each line: tatoeba id, kind, text before the gap, the gap words (space separated, in the right order), text after the gap.
The rules are deliberately narrow (TIGER part-of-speech tags), so that the order in the corpus is the only natural one:
  ns_konj / ns_gruppe  ", dass/weil/wenn/ob ... VERB"      a subordinate clause between commas, finite verb last (gruppe: two or more verbs at the end)
  ns_w                 ", wo/was/warum ... VERB."          indirect question, finite verb last, sentence not a question
  relativ              ", der/die/in dem ... VERB"         relative clause, finite verb last
  zu_inf               ", (um) ... zu VERB"                infinitive clause without a finite verb
  frage                "Wann ___?" / "___ wort?"           W-question (the question word stays) or yes/no question (the last word stays)
  v2                   "Gestern ___."                      adverb first, then finite verb, then pronoun subject
  nicht / klammer / mittelfeld / ersatzinf   "Ich ___."    pronoun subject stays; the rest is the gap
Gaps have 3 to 7 words and at most three words between the first word and the verb group, so other orders are rare.
"""
import os, sys, re, random, collections
import spacy

NAME_BLOCK = re.compile(r"\b(Tom|Maria|Mary|John|Boston|Marika|Mujo)\b")
BAD = re.compile(r"[0-9\"„“«»()\[\]:;–—…/]|[A-Za-zäöüß]['’]")
FIN = {"VVFIN", "VAFIN", "VMFIN"}
NONFIN = {"VVINF", "VAINF", "VMINF", "VVPP", "VAPP", "VMPP", "VVIZU"}
PRON_SUBJ = {"Ich", "Du", "Er", "Sie", "Es", "Wir", "Ihr", "Man"}
KOUS_OK = {"dass", "weil", "wenn", "ob", "obwohl", "als", "bevor", "nachdem", "damit", "sobald", "falls", "bis", "während", "seit", "seitdem",
           "solange", "indem", "ehe", "sodass", "obgleich"}
CAP = 2500  # per kind

def words(toks):
    return [t.text for t in toks]

def ok_gap(toks, lo=3, hi=7):
    return lo <= len(toks) <= hi and all(t.is_alpha for t in toks)

def segments(doc):
    """comma-separated segments: (start, end) token indices, end exclusive, punctuation excluded"""
    segs, start = [], 0
    for i, t in enumerate(doc):
        if t.text in {",", ".", "!", "?"}:
            if i > start:
                segs.append((start, i))
            start = i + 1
    return segs

def verb_tail(toks):
    """number of verbs at the end of the clause (last one finite)"""
    if not toks or toks[-1].tag_ not in FIN:
        return 0
    n = 1
    while n < len(toks) and toks[-1 - n].tag_ in NONFIN:
        n += 1
    return n

NOMINAL_LEAD = {"ART", "PPOSAT", "PDAT", "PIAT", "PIDAT", "ADJA", "CARD", "PWAT"}
def chunks(toks):
    """phrases of the middle field: a preposition, article and adjectives go with their noun; every other word is its own chunk"""
    out, cur = [], []
    toks = list(toks)
    for i, t in enumerate(toks):
        cur.append(t)
        nxt = toks[i + 1] if i + 1 < len(toks) else None
        if nxt is not None and (t.tag_ in {"APPR", "APPRART"} or (t.tag_ in NOMINAL_LEAD and nxt.tag_ in NOMINAL_LEAD | {"NN", "ADJA", "ADV"})):
            continue  # a preposition always takes what follows; an article/adjective/number only a following noun phrase
        out.append(cur)
        cur = []
    if cur:
        out.append(cur)
    return out

def unambiguous_middle(mid, allow_neg=False):
    """True when the words between the fixed positions have only one natural order: at most one phrase, or pronouns first
    (pronouns before everything else is a rule), or "nicht" after one phrase"""
    cs = chunks(mid)
    if allow_neg:
        cs = [c for c in cs if not (len(c) == 1 and c[0].tag_ == "PTKNEG")]
    if len(cs) <= 1:
        return True
    pron = [c for c in cs if len(c) == 1 and c[0].tag_ in {"PPER", "PRF"}]
    return len(cs) - len(pron) <= 1 and all(c in pron for c in cs[:len(pron)])

def one_finite(toks):
    return sum(1 for t in toks if t.tag_ in FIN) == 1

def classify(doc):
    text = doc.text
    toks = list(doc)
    end = toks[-1].text
    if end not in {".", "!", "?"} or any(t.text in {".", "!", "?"} for t in toks[:-1]):
        return None
    if any(t.tag_ == "NE" for t in toks):
        return None
    if any(t.is_alpha and t.is_oov for t in toks):  # misspellings and very rare words (the corpus has typos: "verlasssen")
        return None
    segs = segments(doc)
    # --- subordinate clauses between commas
    for (s, e) in segs:
        if s == 0 or toks[s - 1].text != ",":
            continue
        seg = toks[s:e]
        if not ok_gap(seg):
            continue
        first = seg[0]
        vt = verb_tail(seg)
        lead = 2 if first.tag_ == "APPR" else 1
        if vt and not unambiguous_middle(seg[lead:len(seg) - vt]):
            continue
        if first.tag_ == "KOUS" and first.lower_ in KOUS_OK and vt and one_finite(seg):
            kind = "ns_gruppe" if vt >= 2 else "ns_konj"
            if len(seg) - vt - 1 <= 4:
                return kind, s, e
        if first.tag_ in {"PWS", "PWAV", "PWAT"} and end != "?" and vt and one_finite(seg) and len(seg) - vt - 1 <= 4:
            return "ns_w", s, e
        if (first.tag_ in {"PRELS", "PRELAT"} or (first.tag_ == "APPR" and len(seg) > 1 and seg[1].tag_ in {"PRELS", "PRELAT"})) and vt and one_finite(seg):
            if len(seg) - vt - 1 <= 4:
                return "relativ", s, e
        if not any(t.tag_ in FIN for t in seg) and (seg[-1].tag_ == "VVIZU" or (len(seg) >= 2 and seg[-2].tag_ == "PTKZU" and seg[-1].tag_ in {"VVINF", "VAINF"})):
            if len(seg) <= 6:
                return "zu_inf", s, e
    if len(segs) != 1:
        return None
    s, e = segs[0]
    seg = toks[s:e]
    if not (4 <= len(seg) <= 8) or not all(t.is_alpha for t in seg):
        return None
    # --- questions
    if end == "?":
        tail = 0
        while tail < len(seg) - 2 and seg[-1 - tail].tag_ in NONFIN | {"PTKVZ"}:
            tail += 1
        if not unambiguous_middle(seg[2:len(seg) - tail], allow_neg=True):
            return None
        if seg[0].tag_ in {"PWS", "PWAV"} and seg[1].tag_ in FIN and one_finite(seg):
            return "frage", 1, e          # "Wann ___?"
        if seg[0].tag_ in FIN and one_finite(seg) and len(seg) <= 7 and seg[-1].tag_ in NONFIN | {"PTKVZ"}:
            return "frage_jn", 0, e - 1  # "___ gekauft?": the second verb part stays, the learner orders verb, subject and middle
        return None
    # --- main clauses with a pronoun subject first
    if seg[0].text in PRON_SUBJ and seg[1].tag_ in FIN and one_finite(seg):
        rest = seg[1:]
        if len(rest) > 7:
            return None
        tags = [t.tag_ for t in rest]
        tail = 0
        while tail < len(rest) - 1 and rest[-1 - tail].tag_ in NONFIN | {"PTKVZ", "PTKZU"}:
            tail += 1
        if not unambiguous_middle(rest[1:len(rest) - tail], allow_neg=True):
            return None
        if len(rest) >= 3 and tags[-1] == "VMINF" and tags[-2] in {"VVINF", "VAINF"} and rest[0].lemma_ == "haben":
            return "ersatzinf", 1, e
        if "PTKNEG" in tags:
            return "nicht", 1, e
        if sum(1 for t in rest[1:] if t.tag_ in {"PPER", "PRF"}) >= 2:
            return "mittelfeld", 1, e
        if tags[-1] in NONFIN | {"PTKVZ"} and len(rest) >= 3:
            return "klammer", 1, e
        return None
    # --- adverb first, then the verb, then a pronoun subject
    if seg[0].tag_ == "ADV" and seg[0].lower_ != "bitte" and end == "." and seg[1].tag_ in FIN and seg[2].tag_ == "PPER" and one_finite(seg) and len(seg) <= 8:
        tail = 0
        while tail < len(seg) - 3 and seg[-1 - tail].tag_ in NONFIN | {"PTKVZ"}:
            tail += 1
        if not unambiguous_middle(seg[3:len(seg) - tail], allow_neg=True):
            return None
        return "v2", 1, e
    return None

ONLY = os.environ.get("ONLY_WORDS")  # a file of nouns: only sentences with one of them (data/grammar/people_targets.txt)
OUT = os.environ.get("OUT", "data/order_corpus.tsv")

def main(paths):
    only = None
    if ONLY:
        ws = [w.strip() for w in open(ONLY, encoding="utf-8") if w.strip() and not w.startswith("#")]
        only = re.compile(r"\b(" + "|".join(map(re.escape, ws)) + r")(s|es|en|n|e|innen)?\b")
    nlp = spacy.load("de_core_news_md", disable=["ner", "parser", "lemmatizer"] if False else ["ner", "parser"])
    rows = []
    for p in paths:
        for line in open(p, encoding="utf-8"):
            parts = line.rstrip("\n").split("\t")
            if len(parts) < 2:
                continue
            sid, text = parts[0], (parts[2] if len(parts) >= 3 and parts[1] == "deu" else parts[1])
            n = len(text.split())
            if not (4 <= n <= 14) or BAD.search(text) or NAME_BLOCK.search(text) or not text[-1] in ".!?":
                continue
            if only and not only.search(text):
                continue
            rows.append((sid, text))
    print("candidates", len(rows), file=sys.stderr)
    out = collections.defaultdict(list)
    seen_gaps = set()
    for (sid, text), doc in zip(rows, nlp.pipe((t for _, t in rows), batch_size=2000)):
        r = classify(doc)
        if not r:
            continue
        kind, s, e = r
        toks = list(doc)
        gap = words(toks[s:e])
        if kind == "frage_jn":
            kind = "frage"
            gap = gap[:]
            gap[0] = gap[0].lower() if gap[0] not in {"Sie", "Ihnen", "Ihr"} else gap[0]
        key = (kind, " ".join(gap).lower())
        if key in seen_gaps:
            continue
        seen_gaps.add(key)
        before = doc[:s].text if s else ""
        after = doc[e:].text
        # text before/after the gap as it appears in the sentence (spacing of punctuation as in the source)
        idx_b = toks[s].idx
        idx_a = toks[e - 1].idx + len(toks[e - 1].text)
        before, after = text[:idx_b].rstrip(), text[idx_a:]
        out[kind].append((sid, kind, before, " ".join(gap), after))
    rng = random.Random(3)
    lines = []
    for kind, items in sorted(out.items()):
        rng.shuffle(items)
        print(kind, len(items), file=sys.stderr)
        lines += ["\t".join(x) for x in items[:CAP]]
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("# tatoeba_id\tkind\tbefore\tgap words\tafter  (script/grammar/order_corpus.py; Tatoeba, CC BY 2.0 FR)\n")
        f.write("\n".join(lines) + "\n")
    print("written", len(lines), file=sys.stderr)

if __name__ == "__main__":
    main(sys.argv[1:])
