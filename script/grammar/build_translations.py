#!/usr/bin/env python3
"""Adds the translations in data/translations/src/pending.txt (lines "lemma|en|fr") to data/translations/en.yaml and fr.yaml, for the
nouns the learner clicked before they had one (storage/untranslated_words.tsv, Content::Glossary.record_pending!). Existing entries
are kept as they are."""
import json, os, re
root = os.path.join(os.path.dirname(__file__), "..", "..", "data", "translations")
pending = []
for line in open(os.path.join(root, "src", "pending.txt"), encoding="utf-8"):
    parts = line.rstrip("\n").split("|")
    if len(parts) == 3 and not parts[0].startswith("#"):
        pending.append(parts)
added = 0
for i, lang in enumerate(["en", "fr"]):
    path = os.path.join(root, f"{lang}.yaml")
    text = open(path, encoding="utf-8").read()
    have = set(re.findall(r"^([^#\s][^:]*):", text, re.M))
    new = [p for p in pending if p[0] not in have]
    if new:
        with open(path, "a", encoding="utf-8") as f:
            for p in new:
                f.write(f"{p[0]}: {json.dumps(p[1 + i], ensure_ascii=False)}\n")
    added = max(added, len(new))
print(f"added {added}")
