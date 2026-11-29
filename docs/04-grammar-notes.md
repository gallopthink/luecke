# Grammar notes (grammar-linguist)

Status (revision 2, after the design gate): all data in `data/grammar/` validates (`script/grammar/validate_all.py`: 0 errors, 0 warnings). Nobody except the agent has reviewed the German. By owner decision all 20 rule cards ship with `reviewed: false` (`reviewed_by: "nicht geprüft (KI-Entwurf, Muttersprachler-Prüfung nach dem Start)"`); the unreviewed state must be visible in admin. A native-speaker pass is a post-launch task.

Regenerate and validate everything with `cd script/grammar && python3 build_data.py` (number cues, frames, seeds, fixtures, cards, then `validate_all.py`). `frames.yaml`, `seed_sentences.yaml`, `number_cues.yaml`, `number_test_cases.yaml` and `rulecards/*.yml` are generated; edit the sources in `script/grammar/src/`.

## 1. Modelling decisions

**Facet model.** An exercise gap is described by facets (case, gn, det_type, decl, plural_class, word_class, ...). A decision table in `taxonomy.yaml` maps every facet combination to exactly one rule-context (RC). The most specific RC `attrs` match wins. A tie or an uncovered combination is an error. Validator result: 242 facets, 0 uncovered, 0 ambiguous.

**Granularity: 153 RCs in 20 rules and 7 topics.** The brief asks for a fine grain (e.g. Dativ + feminin + bestimmter Artikel). The product needs enough attempts per RC to estimate mastery. With 153 RCs and 717 seeds, each RC has at least 2 seeds; the generator adds the rest. Splits that were kept:
- articles: case x gn x def/indef (the learner's error differs per cell, e.g. `dem` vs `der`);
- adjectives: weak/mixed/strong x case x gn (the endings `-e` vs `-en` are the core confusion);
- nouns: plural class, Dativ-Plural -n, n-Deklination, Genitiv -(e)s as separate RCs.
Splits that were merged: possessive and kein- articles share the indef cells; `PRON.POSS` is one rule with case/gn cells.

**Paradigms** (`paradigms.yaml`) are hand-written, 326 cells, all filled. The independent mini-inflector (`script/grammar/miniinfl.py`) recomputes every seed answer from paradigms and lexicon. It shares no code with the data builders.

**Answer variants.** `answers` equals the set of valid forms. Genitiv -s/-es nouns list both variants only where both are normal (e.g. Tag: Tages/Tags). Where one form is clearly standard the other is not listed (conservative; see open questions).

**Wechselpräpositionen** are only used in frames and seeds with an unambiguous Wo?/Wohin? context (`direction: wo|wohin`, `case_locked: false`); the ambiguity validator accepts these.

**Genitiv frames.** Genitiv frames exclude `det: none`, except dedicated "strong" frames (det none + 1-2 adjectives, after wegen/trotz/aufgrund/während) that provide the `ADJ.GEN.*.STRONG` coverage.

**Chips (A-37).** The determiner chip is the nominative singular of the noun's own gender (`die Lampe`, `eine Lampe`, `meine Lampe`, `diese Lampe`), also for plural gaps and oblique cases; a gender-blind `der` misled learners (feminine Dativ vs. masculine). Gender is therefore revealed by the chips and no longer tested by them; the article's case form is what is tested.

**Pronouns.** Personal/reflexive chips are the lemma (`ich`, `sich`); relative/demonstrative chips are the nominative of the antecedent's gender (`der/die/das`, plural `die`); possessive pronoun chips are `mein`/`meine`. The plural noun chip is the singular lemma. Possessive pronouns use `lemma` (possessor) + `gn` (possessed).

## 2. Known ambiguities

| Case | Handling |
|---|---|
| Wechselpräpositionen (in, an, auf, ...) | disambiguated with Wo?/Wohin? context only |
| wegen/trotz/während + Dativ (colloquial) | the engine accepts only the Genitiv (standard written German). The B1 variant of the ART.GEN card now says that spoken German often uses the Dativ after wegen/trotz and that the Genitiv applies in written and formal texts; the `dat_for_gen` error note stays A1-safe ("Viele sagen hier den Dativ, aber der Genitiv ist richtig") |
| `mancher` / `solcher` | removed from the demonstratives (`dem` lemma list and the miniinfl): the adjective ending after them varies (weak or strong: "manche guten" / "manche gute"), so the answer key could not be unique. `jeder`, `jener`, `dieser`, `welcher`, `alle` stay |
| Number of the gap (`den neuen Kollegen` vs. `dem neuen Kollegen`, ...) | revision 2: the sentence outside the gap must force exactly one number, see section 7 |
| `uns`, `euch` are identical in Akkusativ and Dativ | RC attrs list both cases; error patterns do not claim a case confusion for these forms |
| `sie` / `Sie` | the formal `Sie` is capitalised and its own person key `formal`; whether the checker should accept lower case `sie` for formal `Sie` is open (see questions) |
| `seiner`/`dessen`, `ihrer`/`deren` | possessive pronoun vs. genitive demonstrative are separate RCs; sentences make the choice unambiguous |
| Dativ-e (`dem Hunde`) | not trained; the answer key lists the standard form only |
| `der Leiter` (m) / `die Leiter` (f, ladder) | only the person reading is in the lexicon |

## 3. Deliberately excluded

- Verbs, tenses, word order (out of scope). Verbs and prepositions appear only as case triggers.
- `Eltern`, `Leute`, `Ferien` and other plural-only nouns: the gap needs a singular lemma/gender for the chip and the inflector.
- Genitive personal pronouns (`meiner`, `deiner`) beyond a C1 rule card; no seeds because usage is rare and stylistically marked.
- Apostrophe genitives and name genitives (`Annas`), proper nouns generally.
- Adjectives as nouns (`der Angestellte`) are not in the lexicon (optional section 4.1 of the format).
- Comparative and superlative adjective endings.
- Colloquial reductions (`'nen`, `ne`, `nem`).

## 4. Extensions to `docs/data-formats.md`

Each was necessary for the shipped data; all are optional for the loader to use and listed in the sections named:

1. Section 4: noun key `verified: false`.
2. Section 5: error-pattern facets `ending` and `typed` with closed vocabularies.
3. Section 6: `blocked_terms` inline in `topics.yaml` (no separate file).
4. Section 7: `gap.nouns` allow-list; keyed slots (mapping keyed by person or gn); `construction` triggers with free ids; domain-filter semantics.
5. Section 9: possessive-pronoun gap shape with `lemma`.
6. (revision 2) Section 5: `reviewed: false` ships, B1 ART.GEN variant mentions the colloquial Dativ.
7. (revision 2) Section 7: single-number np frames, `number_cue` (with `slot: tail`), gender-keyed `tail` slot, mass-noun frames, `*.mass.*` and `*.strong.pl.*` ids, generated-file note.
8. (revision 2) Section 8: `blocklist_de.txt`, `number_cues.yaml`, `number_test_cases.yaml`.
9. (revision 2) Section 9: mandatory `number_forced_by` and `frame` on seeds, the detection rules, frame conformance and the 15% rule.

## 5. `verified: false`

Sources: the pip package `german-nouns` (Wiktionary-derived). Wiktionary, DWDS and Duden were blocked by the sandbox proxy, so no web check was possible.

- Compounds not in the Wiktionary dump (gender follows the head noun, so I am confident, but not source-checked): Zielvereinbarung, Mitarbeitergespräch, Internetverbindung, Arbeitsweg, Deutschlandticket, Betriebsarzt, Bürgeramt, Videoanruf, Gleitzeit, Betriebsausflug, Solarenergie, Kundenberater, Kundenberaterin.
- Variable gender or usage: Azubi, Laptop, Headset, Podcast, Plastik, Yoga, Burnout, E-Mail, App.

Other flags from the noun check that I left as chosen (gender is standard; Wiktionary lists homonyms): Kunde, Tag, Monat, Moment, Morgen, Mensch, Bus, Viertel, See, Post, Stift, Teller, Messer, Leiter. Singular-only nouns where Wiktionary lists a rare plural (Hilfe, Unterstützung, Kommunikation, Verkehr, Teilzeit, Arbeitsbelastung, Klimawandel, Hitze, Regen, Sonne) are treated as singular-only on purpose, because the plural is rare or specialised.

## 6. Validation summary

`script/grammar/validate_all.py` runs: YAML parse (29 files), paradigm cells (326), taxonomy decision table (242 facets, 0 uncovered, 0 ambiguous), lexicon cross-references, frames (653; every RC reachable from >= 12 distinct frames from >= 2 domains; every np tail validated per gender), rule cards (20 cards, 59 error patterns, every RC covered exactly once, all `reviewed: false`), AC-30 word-list check, the number-reading check (below), the display-name blocklist, and seed recomputation by the independent inflector.

Seed coverage: 749 seeds; A1 158, A2 230, B1 228, B2 102, C1 31; work share 0.474; all 34 domains used; 0 cliché seeds; every RC has at least 2 seeds with different frames.

## 7. Number forcing (revision 2, design gate)

Owner decision: a gap is only used when the sentence outside the gap forces exactly one grammatical number. Chips carry no number cue.

**Implementation.** `script/grammar/numcheck.py` is the reference implementation of the number-reading check; `number_cues.yaml` holds its vocabulary (214 sg and 225 pl finite-verb forms, numerals, quantifiers, `beide`, relative/personal pronouns). A cue only counts when it bears on the gap: (1) a numeral/quantifier directly before the gap, (2) subject agreement for nominative gaps, (3) the clause directly after the gap clause (relative clause or `denn/und/aber er/sie/es ...`) with an agreeing verb. A rule-out list covers competing antecedents, nouns between the gap and the relative clause, a repeated tail pronoun, and conflicting cues. `ist`/`hat` in the main clause is never a cue for an object gap. `mancher`, `manche` are not in the quantifier list on purpose.

**Seeds.** All 749 seeds carry `number_forced_by` (106 verb agreement, 444 antecedent clause, 19 numeral, 18 quantifier, 2 coordination, 160 fixed for pronouns). About 450 sentences were reworded (for example seed.0005 now reads "Die Teamleiterin dankt ___, die letzte Woche so viel geholfen haben."). `validate_numbers.py` checks, for every np seed, that the admitted set equals `{gap.number}`, that the declared cue is present, and that the flipped number is rejected.

**Frames.** The 155 old np frames were rebuilt as single-number frames: 922 frames after the build phase (np 577, pronoun 345). Per case there are sg, pl and mass-noun frames; the genitive also has dedicated plural-without-article frames (`ADJ.GEN.PL.STRONG`). Tails are generated from a clause bank restricted by semantic class (`src/frames_np.py`, `BANK`) and verified by `numcheck` for every gender before a noun is admitted to a pool.

**Frame targets.** Every RC is reachable from at least 12 distinct frames (minimum 12, median 27). 447 of 749 seeds name a `frames.yaml` frame (249 distinct frames used); the other 302 keep their own id as `frame` (they conform to no frame, mostly because their number cue is a numeral/quantifier or their trigger has no frame). No frame produces more than 15% of an RC's seeds.

**Round 2 (critic).** (M2) `keine`/`kein` are no longer cues (fixtures with `keine ___` plural and feminine singular are rejected as ambiguous). (M1) `frame_coverage.yaml` counts frames per RC at the RC's level or one above; all A1 RCs have >= 16, 85 of 153 RCs have >= 16, the rest have `window = min(15, n-1)`. 114 frames were added (broad A1/A2 pronoun frames for `PRON.PERS.AKK.*`, `PRON.PERS.DAT.*`, `PRON.PERS.NOM.*`; dative/accusative/genitive person frames at B1/B2; umlaut-plural frames). (M4) 168 A1-C1 seeds got hand-written clue sentences (`src/numfix_manual2.py`): the A1/A2 `denn ... ist zu teuer` tails are gone (1 `denn` left, was about 90), replaced by a following sentence (`Ich nehme ___ mit. Er ist groß.`, 63), `weil/obwohl/aber/und` (49) and relative clauses (79); 32 new seeds (`src/seeds_12.py`) add numeral/quantifier gaps (`zwei ___`, `viele ___`, `beide ___`), `alle/beide` after the gap and more subject gaps with verb agreement. A1/A2 cue kinds now: 192 antecedent (was 195 of 356), 94 verb agreement, 21 numeral/quantifier/coordination (was 2), 81 fixed. No tail phrase occurs twice within one RC except where a dative/accusative pair deliberately shares it. Rendered text has no space before punctuation (also checked by the validators). All scripts are path-independent (`_boot.py`).

**Test.** `number_test_cases.yaml` (35 cases, hand-written expectations asserted in `gen_number_tests.py`) is the shared fixture set; the Ruby `NumberCue` test must reproduce it. The first fixture is the old seed.0005 shape ("... dankt ___ für die schnelle Hilfe.", admitted {sg, pl}, invalid).

## 8. Display-name blocklist

`data/grammar/blocklist_de.txt`: 77 entries (insults and vulgar language, extremism and violence, sexual terms, reserved or misleading names such as admin, support, team, Lücke). 27 are whole-word entries (`=`) to avoid false hits ("Steam", "Sicherheitslücke"). Matching and normalisation are described in `data-formats.md` section 8 and in the file header. It is a starting list: the admin interface should extend it; it does not replace the report function. `validate_blocklist.py` checks that no substring entry hits the vocabulary of the app.

## 9. Open questions and known limits

1. **Native review is outstanding** (all cards, the 22 `verified: false` nouns, the conservative `gen_sg` variants).
2. **Ruby `NumberCue` must implement the positional rules** of `numcheck.py` (gap clause, directly following clause, rule-out list). A plain token scan would accept `sind` in a main clause as a cue for an object gap. The fixture file is the contract.
3. **`number_cue.slot` and the `tail` slot** (gender-keyed) extend the architect's section 10.3 example because the cue text depends on the noun's gender. Alternative: store one frame per gender (3x more frames).
4. **Seeds without a frame family.** 302 seeds use their own id as `frame`. Counting them as "distinct frames" would inflate the 12-per-RC target, so the target is counted on `frames.yaml` ids only.
5. **Remaining thin RCs (M1).** 9 RCs with >= 5 seeds stay below 16 band frames (ADJ.DAT.F.WEAK 15, ADJ.DAT.N.WEAK 15, ADJ.GEN.F.WEAK 15, PRON.PERS.GEN.ALL 12, PRON.REFL.AKK.3 13, PRON.REFL.DAT.3 10, NOUN.PL.IRREGULAR 15, NOUN.NDECL.AKK 11, NOUN.NDECL.GEN 14) and 12 RCs with 2-4 seeds (ADJ.*.STRONG at B1/C1, PRON.REL.DAT.PL ...) have 3-9; the selector reads `window` from `frame_coverage.yaml`.
5b. **Tails state a concrete property, never a reason that is not one (owner feedback 2026-10).** The number cue of an oblique-case gap is a relative clause that says something checkable about the noun class ("..., die in Köln sitzt", "..., der neu hier ist"; `frames_np.BANK` and `frames_life.LIFE_BANK`). There is no "denn/weil" tail any more, no class-free generic clause ("sehr gut", "für uns wichtig") and no bare evaluative adjective as a reason ("denn sie ist sehr nett"): a second clause needs a real logical relation to the main clause (cause, consequence, contrast, time). Hand-written seed reasons ("weil sie bald Geburtstag hat", "weil er krank ist") are kept; seed sentences whose only second clause was a filler reason were cut (their ids stay unused) or got a relative clause. `Content::TailAudit` (lib/content/tail_audit.rb, mirrored by script/grammar/tailrules.py) rejects bland denn/weil/obwohl/aber clauses and checks that a tail pronoun agrees with the gap noun; `Content::Plausibility` applies it to Mock and Claude output.
6. **Nouns without a usable tail** were removed from a frame's pool (for example feminine nouns in frames whose subject is feminine). Pools stay >= 5; check `build_frames.py` notes for the few frames that were dropped (no count noun in the pool: `gen.zugunsten.nachhaltig.*`, `dat.mit.zutat.strong.pl`, ...).
7. **`sie` / `Sie`**: the checker decides whether lower-case `sie` is accepted for formal `Sie` (not specified yet).
8. **AC-30 exemptions**: A1 triggers quote forms in „...“ and the Fehler/Richtig sample in `mistake_de`; those quoted parts are not checked against the A1 word list.
9. **PRON.POSS.DAT** attrs list `[dat, gen]` for the stand-alone possessive pronoun; confirm that the loader accepts a list there.
10. **Plural-only nouns** (`Eltern`, `Leute`, `Ferien`) are excluded because the chip needs a singular lemma.

**Build phase (round 3).** (1) seed.0701 and seed.0714 now carry a "Wo ...?" cue, so 'in' is unambiguously dative; `validate_all.py` has a check for two-way prepositions without direction (a frame `direction` counts). (2) Frames 653 -> 922 (np 577, pron 345): every one of the 153 RCs has `frames_band` >= 16 and `capacity` >= 24 (`validate_frames.py` fails otherwise); the Ruby eligible count is also >= 16 everywhere, so all windows are 15. (3) Identical sentence text across frames: 70 frame pairs (mostly genitive `.pl.01` vs `.strong.pl.01`) plus nominative frames whose text is noun-independent. A data-level guarantee is impossible, because the same text legitimately has different gaps in different RCs. Recommendation for Ruby: dedup on the normalized sentence text with the gap marker (before + "___" + after) per RC or served window, not on a digest that includes the answers.

**Case government (rev 4, owner feedback).** The old "Regel ansehen" card only described the case; the reason is usually the verb or preposition. Ten government cards (`GOV.*`, `kind: government`) now explain it: Kasus erkennen, Verben mit Akkusativ / Dativ / Dativ + Akkusativ / Genitiv / fester Präposition, Präpositionen mit Akkusativ / Dativ / Genitiv, Wechselpräpositionen. Decisions: (1) the word lists in the cards are generated from `lexicon.yaml` and checked against it, so a list can never name a word with the wrong government; `bis` (A2) and `entlang` (B1) were added to the lexicon because the owner asked for them in the Akkusativ list (`entlang` only after the noun; before it, the formal Genitiv is noted). (2) The Wechselverben (liegen/legen, stehen/stellen, hängen, sitzen/setzen) are not government verbs and are not in the lexicon; they appear only inside the Wechselpräpositionen card as paired example sentences. (3) `wegen`, `trotz`, `während`, `statt` stay Genitiv; the cards say that spoken German often uses the Dativ. (4) `glauben` takes the person in the Dativ, a thing in the Akkusativ; `erlauben`, `verbieten` have Dativ (person) + Akkusativ (thing). (5) Verbs with Genitiv (C1) are rare and formal; the card names an everyday alternative ("sich erinnern an" instead of "gedenken"). (6) Not listed on purpose: verb + preposition pairs whose verb is not in the lexicon (e.g. teilnehmen an, warten auf); add them to the lexicon first. (7) Mapping trigger -> card is `data/grammar/government.yaml`; all 1,686 seed and frame triggers resolve.

## 10. Real-life shift (owner decision A-39/A-40)

- New sources: `script/grammar/src/frames_life.py` (real-life frames, tone-tagged `LIFE_BANK` tail clauses pos/neg/any so a grumpy clause never follows a friendly frame), `seeds_13.py` (201 seeds), `nouns_d.txt` (new nouns), `regional.txt` (-> `regional.yaml`).
- Legacy frames keep their previous noun inventory: `legacy_nouns.txt` plus `LEGACY_ONLY` in `numcheck.py` make the number-forcing checks of old frames ignore the new nouns, so adding vocabulary cannot invalidate existing frames. One legacy frame (`akk.liefern.mass.01`) now starts with "Spanien" because "Region" became a lexicon noun.
- `tail_clauses.yaml` merges the legacy bank and the life bank; the optional key `life_sems` marks classes for which the life bank also uses a clause. `Content::Plausibility` accepts such a clause (without the "denn" verb whitelist) only in frames of the life domains.
- Register: informal frames carry `register: informal`; `SpecPlanner` picks the domain by weight and `cefr_min`, with work probability 0.30, and the spec's register is the frame's register. The Claude prompt asks for real-life topics, mild negative feelings, particles and the regional list, in standard spelling.
- Doubtful for a native review: regional words used in informal seeds (Späti, Stulle, Schrippe, Kölsch) are correct standard-spelling regionalisms, but their regional reach is wider than the tag suggests (Stulle is also Hamburg/Ruhrgebiet).
