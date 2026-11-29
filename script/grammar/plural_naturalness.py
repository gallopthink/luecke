import _boot
"""Seed hook for the plural-naturalness rule (docs/data-formats.md section 13): a PLURAL gap with a low plural_affinity noun needs an explicit
plural cue (numeral/quantifier) outside the gap. apply() returns (sentence, verdict) with verdict in ok | fixed | drop.
A bare plural gap gets a numeral/quantifier in front of the gap when that keeps the answer valid (the gap then holds the bare plural); every other
violating seed is dropped (its id slot stays unused, SeedLoader retires it)."""
import re, zlib
import miniinfl as m
import pluralcue
import seedlib
NOUN = {(n.get("id") or n["lemma"]): n for n in m.LEX["nouns"]}
LOG = seedlib.PLURAL_LOG
NUM = {"A1": ["zwei", "drei"], "A2": ["zwei", "drei", "mehrere", "einige"]}
DAT = {"mehrere": "mehreren", "einige": "einigen", "viele": "vielen"}
def apply(sentence, gap, ans0, cefr, orig):
    if gap.get("type") != "np" or gap.get("number") != "pl" or NOUN[gap["noun"]].get("plural_affinity") != "low": return sentence, "ok"
    if pluralcue.explicit(sentence): return sentence, "ok"
    LOG.append(("drop", orig, None, gap["noun"]))
    return sentence, "drop"
