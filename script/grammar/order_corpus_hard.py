"""Harder word order, B1 to C2 -> data/order_corpus_hard.tsv (owner, 2026-12-20: "we need more, this needs to go up to C2" -> "(B) yes").

Run (needs spaCy + de_core_news_md):  python3 script/grammar/order_corpus_hard.py /tmp/deu.tsv
Same line format as data/order_corpus.tsv (Content::Corpus::OrderImporter reads both). Kinds, each with only one natural order:
  ns_vorfeld    B1  "Weil es regnet, ___."                  a subordinate clause first: the main clause starts with its verb
  je_desto      B2  "Je länger ich warte, desto ___."       desto + comparative, then the verb, then the subject
  tekamolo      B2  "Ich fahre ___."                        time, then manner (mit …), then place (nach / in / zu …)
  ns_ersatz     C1  "…, dass er ___."                       two infinitives in a subordinate clause: "hat kommen müssen"
  konditional   C1  "___, würde ich kommen."                a condition without wenn: the verb first (Hätte ich Zeit, …)
  verschachtelt C1  "…, dass der Mann, der dort steht, ___." the outer clause ends after the inner one: its verb comes last
  partizip      C2  "Die ___ Fabrik …"                      an extended participle before the noun (die seit Jahren leer stehende Fabrik)
"""
import sys, re, random, collections
import spacy
sys.path.insert(0, "script/grammar")
from order_corpus import NAME_BLOCK, BAD, FIN, NONFIN, PRON_SUBJ, KOUS_OK, segments, verb_tail, unambiguous_middle, one_finite, chunks

CAP = 1500
TIME_ADV = {"heute", "morgen", "gestern", "jetzt", "bald", "später", "früher", "nachher", "abends", "morgens", "nachts", "mittags",
            "übermorgen", "vorgestern", "sofort", "gleich", "damals", "immer", "oft", "manchmal", "nie", "selten", "täglich"}
PLACE_PREP = {"nach", "in", "im", "ins", "zu", "zum", "zur", "an", "am", "ans", "auf", "aus", "bei", "beim"}
COND_VERB = {"hätte", "hätten", "hättest", "wäre", "wären", "wärst", "würde", "würden", "könnte", "könnten", "sollte", "sollten",
             "hätt", "müsste", "dürfte"}


def alpha(toks):
    return all(t.is_alpha for t in toks)


def classify(doc):
    toks = list(doc)
    end = toks[-1].text
    if end not in {".", "!", "?"} or any(t.text in {".", "!", "?"} for t in toks[:-1]):
        return None
    if any(t.tag_ == "NE" for t in toks) or any(t.is_alpha and t.is_oov for t in toks):
        return None
    segs = segments(doc)
    # --- je … desto
    if toks[0].lower_ == "je" and len(segs) == 2:
        s, e = segs[1]
        seg = toks[s:e]
        if seg[0].lower_ in {"desto", "umso"} and len(seg) >= 4 and seg[2].tag_ in FIN and alpha(seg) and one_finite(seg) and len(seg) <= 7:
            return "je_desto", s + 1, e
    # --- a condition without "wenn": "Hätte ich Zeit, würde ich kommen."
    if len(segs) == 2 and toks[0].lower_ in COND_VERB and toks[0].tag_ in FIN and end == ".":
        s, e = segs[0]
        seg = toks[s:e]
        s2, e2 = segs[1]
        if 3 <= len(seg) <= 6 and alpha(seg) and toks[s2].tag_ in FIN and one_finite(seg) and seg[1].tag_ in {"PPER"} | {"ART", "PPOSAT"}:
            if unambiguous_middle(seg[2:len(seg) - verb_tail(seg[1:]) if False else len(seg)], allow_neg=True):
                return "konditional", s, e
    # --- subordinate clause first, then the main clause with its verb first
    if len(segs) == 2 and toks[0].tag_ == "KOUS" and toks[0].lower_ in KOUS_OK - {"dass", "ob"} and end == ".":
        s0, e0 = segs[0]
        if verb_tail(toks[s0:e0]) and one_finite(toks[s0:e0]):
            s, e = segs[1]
            seg = toks[s:e]
            if 3 <= len(seg) <= 6 and alpha(seg) and seg[0].tag_ in FIN and seg[1].tag_ == "PPER" and one_finite(seg):
                tail = 0
                while tail < len(seg) - 2 and seg[-1 - tail].tag_ in NONFIN | {"PTKVZ"}:
                    tail += 1
                if unambiguous_middle(seg[2:len(seg) - tail], allow_neg=True):
                    return "ns_vorfeld", s, e
    # --- nested: "…, dass der Mann, der dort steht, mein Nachbar ist."
    if len(segs) >= 3 and end == ".":
        (a0, a1), (b0, b1), (c0, c1) = segs[-3], segs[-2], segs[-1]
        outer, inner, tail = toks[a0:a1], toks[b0:b1], toks[c0:c1]
        if outer and outer[0].tag_ == "KOUS" and outer[0].lower_ in KOUS_OK and a0 > 0 and not any(t.tag_ in FIN for t in outer) \
                and inner and inner[0].tag_ == "PRELS" and verb_tail(inner) and 2 <= len(tail) <= 5 and alpha(tail) and verb_tail(tail) \
                and one_finite(tail) and unambiguous_middle(tail[:len(tail) - verb_tail(tail)]):
            return "verschachtelt", c0, c1
    # --- two infinitives in a subordinate clause: ", dass er hat kommen müssen"
    for (s, e) in segs:
        if s == 0 or toks[s - 1].text != ",":
            continue
        seg = toks[s:e]
        if seg[0].tag_ == "KOUS" and len(seg) >= 5 and seg[-1].tag_ == "VMINF" and seg[-2].tag_ in {"VVINF", "VAINF"} and seg[-3].tag_ == "VAFIN" \
                and seg[-3].lemma_ == "haben" and alpha(seg) and len(seg) <= 8:
            mid = seg[1:-3]
            if unambiguous_middle(mid[1:] if mid and mid[0].tag_ == "PPER" else mid, allow_neg=True):
                return "ns_ersatz", s + 1, e
    if len(segs) != 1:
        return None
    s, e = segs[0]
    seg = toks[s:e]
    if not alpha(seg):
        return None
    # --- time, manner, place: "Ich fahre morgen mit dem Zug nach Berlin."
    if seg[0].text in PRON_SUBJ and len(seg) >= 6 and seg[1].tag_ in FIN and one_finite(seg) and end == ".":
        cs = chunks(seg[2:])
        if len(cs) == 3 and len(cs[0]) == 1 and cs[0][0].lower_ in TIME_ADV and cs[1][0].lower_ in {"mit", "ohne"} and cs[1][0].tag_ == "APPR" \
                and cs[2][0].lower_ in PLACE_PREP and cs[2][0].tag_ in {"APPR", "APPRART"} and len(cs[1]) >= 2 and len(cs[2]) >= 2:
            return "tekamolo", 2, e
    # --- extended participle: "Die seit Jahren leer stehende Fabrik …" (a phrase between the article and a participle)
    PART = re.compile(r"(end(e|en|em|er|es)|^ge\w+(t|en)(e|en|em|er|es)|\w+(iert|ge\w+t)(e|en|em|er|es))\Z")
    for i, t in enumerate(toks):
        if t.tag_ != "ART" or i + 4 >= len(toks) or toks[i + 1].tag_ not in {"ADV", "APPR", "ADJD", "PTKNEG"}:
            continue
        j = i + 1
        while j < len(toks) and j - i <= 5 and toks[j].tag_ in {"ADV", "APPR", "APPRART", "ART", "NN", "ADJD", "PTKNEG"}:
            j += 1
        if j < len(toks) and toks[j].tag_ == "ADJA" and PART.search(toks[j].lower_) and j + 1 < len(toks) and toks[j + 1].tag_ == "NN" \
                and j - i >= 3 and alpha(toks[i + 1:j + 1]):
            return "partizip", i + 1, j + 1
    return None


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
            if not (5 <= n <= 18) or BAD.search(text) or NAME_BLOCK.search(text) or text[-1] not in ".!?":
                continue
            rows.append((sid, text))
    print("candidates", len(rows), file=sys.stderr)
    out = collections.defaultdict(list)
    seen = set()
    for (sid, text), doc in zip(rows, nlp.pipe((t for _, t in rows), batch_size=2000)):
        r = classify(doc)
        if not r:
            continue
        kind, s, e = r
        toks = list(doc)
        gap = [t.text for t in toks[s:e]]
        if s == 0:  # the gap opens the sentence: no capital letter to give the first word away
            gap[0] = gap[0].lower() if gap[0] not in {"Sie", "Ihnen", "Ihr"} else gap[0]
        key = (kind, " ".join(gap).lower())
        if key in seen or not (2 <= len(gap) <= 7):
            continue
        seen.add(key)
        idx_b = toks[s].idx
        idx_a = toks[e - 1].idx + len(toks[e - 1].text)
        out[kind].append((sid, kind, text[:idx_b].rstrip(), " ".join(gap), text[idx_a:]))
    rng = random.Random(7)
    lines = []
    for kind, items in sorted(out.items()):
        rng.shuffle(items)
        print(kind, len(items), file=sys.stderr)
        lines += ["\t".join(x) for x in items[:CAP]]
    with open("data/order_corpus_hard.tsv", "w", encoding="utf-8") as f:
        f.write("# tatoeba_id\tkind\tbefore\tgap words\tafter  (script/grammar/order_corpus_hard.py; Tatoeba, CC BY 2.0 FR)\n")
        f.write("\n".join(lines) + "\n")
    print("written", len(lines), file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv[1:])
