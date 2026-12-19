"""Preposition + article quiz sentences from the Tatoeba corpus -> data/prep_case_corpus.tsv (owner, 2026-12-19: ten sentences per
preposition is "so little"). Learning::PrepCards adds them to its hand-written sentences: "Ich stelle das Fahrrad hinter ___ Zaun."
with der / den / dem / des Zaun to choose from.

Run (needs spaCy + de_core_news_md, not part of the app):
  bzip2 -dc data/corpus/deu_sentences.tsv.bz2 > /tmp/deu.tsv; python3 script/grammar/prep_case_corpus.py /tmp/deu.tsv

Kept: one preposition of Learning::PrepCards followed directly by a definite article and a masculine singular noun (the only gender with
four different forms), in the case that preposition takes; the corpus sentence's own case decides (Wechselpräpositionen: Dativ or
Akkusativ). Where German contracts (im, am, ins, ans, zum, beim, vom) the card uses "dieser" (in diesem Garten), as the hand-written ones do.
Each line: preposition, case, determiner (der/dieser), sentence with "___" before the noun.
"""
import sys, re, random, collections
import spacy

NAME_BLOCK = re.compile(r"\b(Tom|Maria|Mary|John|Boston|Marika|Mujo)\b")
BAD = re.compile(r"[0-9\"„“«»()\[\]:;–—…/]|[A-Za-zäöüß]['’]")
WECHSEL = {"an", "auf", "hinter", "in", "neben", "über", "unter", "vor", "zwischen"}
AKK = {"durch", "für", "gegen", "ohne", "um"}
DAT = {"aus", "außer", "bei", "mit", "nach", "seit", "von", "zu", "gegenüber", "ab"}
GEN = {"wegen", "trotz", "während", "statt"}
DIESER = {"an", "in", "zu", "bei", "von"}  # would be contracted with "dem"/"das": the card says "dieser"
CONTRACT = {"im": ("in", "dat"), "am": ("an", "dat"), "ins": ("in", "akk"), "ans": ("an", "akk"), "zum": ("zu", "dat"), "beim": ("bei", "dat"), "vom": ("von", "dat")}
ART_CASE = {"der": "gen", "den": "akk", "dem": "dat", "des": "gen"}
CAP = 150  # per preposition and case


def main(path):
    nlp = spacy.load("de_core_news_md", disable=["ner", "parser"])
    rows = []
    for line in open(path, encoding="utf-8"):
        parts = line.rstrip("\n").split("\t")
        if len(parts) < 3 or parts[1] != "deu":
            continue
        text = parts[2]
        n = len(text.split())
        if not (4 <= n <= 12) or BAD.search(text) or NAME_BLOCK.search(text) or text[-1] not in ".!?":
            continue
        rows.append(text)
    out = collections.defaultdict(list)
    seen = set()
    for text, doc in zip(rows, nlp.pipe(rows, batch_size=2000)):
        toks = list(doc)
        if any(t.tag_ == "NE" or (t.is_alpha and t.is_oov) for t in toks):
            continue
        for i, t in enumerate(toks[:-1]):
            low = t.lower_
            if t.tag_ == "APPRART" and low in CONTRACT:
                prep, kase = CONTRACT[low]
                noun_i = i + 1
            elif t.tag_ == "APPR" and (low in WECHSEL | AKK | DAT | GEN) and i + 2 < len(toks) and toks[i + 1].tag_ == "ART" and toks[i + 1].lower_ in ART_CASE:
                prep = low
                art = toks[i + 1].lower_
                kase = ART_CASE[art]
                if art == "der":  # der: Genitiv masculine is "des"; "der" here is feminine or plural
                    continue
                noun_i = i + 2
            else:
                continue
            noun = toks[noun_i]
            if noun.tag_ != "NN" or "Masc" not in noun.morph.get("Gender") or "Sing" not in noun.morph.get("Number"):
                continue
            want = {"dat", "akk"} if prep in WECHSEL else ({"akk"} if prep in AKK else {"dat"} if prep in DAT else {"gen"} if prep in GEN else set())
            if kase not in want:
                continue
            if sum(1 for x in toks if x.lower_ in {prep} | {k for k, v in CONTRACT.items() if v[0] == prep}) > 1:
                break
            det = "dieser" if prep in DIESER and kase == "dat" else "der"  # "in den Garten" stays; only "in dem" would be "im"
            start = t.idx
            end = noun.idx
            prep_text = t.text if t.tag_ == "APPR" else (prep.capitalize() if t.text[0].isupper() else prep)
            sentence = text[:start] + prep_text + " ___ " + text[end:]
            key = (prep, sentence.lower())
            if key in seen:
                break
            seen.add(key)
            out[(prep, kase)].append((prep, kase, det, sentence))
            break
    rng = random.Random(5)
    lines = []
    for k in sorted(out):
        items = out[k]
        rng.shuffle(items)
        print(k, len(items), file=sys.stderr)
        lines += ["\t".join(x) for x in items[:CAP]]
    with open("data/prep_case_corpus.tsv", "w", encoding="utf-8") as f:
        f.write("# preposition\tcase\tdeterminer\tsentence  (script/grammar/prep_case_corpus.py; Tatoeba, CC BY 2.0 FR)\n")
        f.write("\n".join(lines) + "\n")
    print("written", len(lines), file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv[1])
