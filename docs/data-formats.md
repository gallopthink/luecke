# Data formats for `data/grammar/` (contract between grammar-linguist and the Ruby loaders)

Status: v1, written by the architect on 2026-10-15. Read together with `docs/02-architecture.md` (sections 4 and 7).
Audience: the **grammar-linguist** (producer) and the **backend / content-pipeline engineers** (consumers: `Grammar::*` loaders).

## 0. Ground rules

1. Location: `data/grammar/` at the **repo root** (the repo root is the Rails app root; there is no `app/` wrapper). Override with `GRAMMAR_DATA_DIR`.
2. Format: YAML as parsed by Ruby `YAML.safe_load_file(path, aliases: true)`. UTF-8, LF, 2-space indent, no tabs, no custom tags. Real umlauts and ß, never transliterations. Quote every string that contains `:`, `#`, `{`, `[`, or starts with `*`, `&`, `!`, or could be read as a bool/number/date (`no`, `yes`, `on`, `1.0`, `2026-01-01`). **Always write the gender class as a quoted string `"n"`** (and prefer quoting `"m"`, `"f"`): bare `n`/`y` are booleans in YAML 1.1 parsers. The loader rejects non-string `gn` values. The case keys `nom`, `akk`, `dat`, `gen` are safe unquoted.
3. Every file has a top-level `version: 1` (integer). The loader refuses unknown versions.
4. **Unknown keys are an error** (typo protection). Missing required keys are an error. Error messages name the file, the record `id`/`lemma`/`code` and the key.
5. Stable IDs: once a rule-context `code` is published it is never renamed or reused (progress is stored against it). To retire one, set `active: false`.
6. Never invent forms. Anything not verified (Duden, DWDS, Wiktionary) is left out and noted in `docs/04-grammar-notes.md`.
7. Lint command (implemented by the backend engineer, runnable by everyone): `bin/rails grammar:check` (checks listed in section 11). It loads every file below, runs all cross-reference checks listed in section 9 and exits non-zero on the first class of errors, printing all of them.
8. Closed vocabularies used in every file (the loader validates against these):

| Key | Allowed values |
|---|---|
| `cefr` | `A1` `A2` `B1` `B2` `C1` |
| `case` | `nom` `akk` `dat` `gen` |
| `gn` ("Genus/Numerus-Klasse") | `m` `f` `n` `pl` (`pl` means plural, all genders). Always quote: `"n"` |
| `det_type` | `def` (der) `indef` (ein) `neg` (kein) `poss` (mein, dein, ...) `dem` (der-words: dieser, jener, jeder, welcher, alle; mancher/solcher are deliberately NOT used: the adjective ending after them varies, weak vs. strong) `none` (zero article) |
| `decl` (adjective declension) | `weak` `strong` `mixed` |
| `word_class` | `art` `adj` `noun` `pron` |
| `pron_type` | `personal` `reflexive` `relative` `possessive` `demonstrative` |
| `person` | `1sg` `2sg` `3sg_m` `3sg_f` `3sg_n` `1pl` `2pl` `3pl` `formal` |
| `phenomenon` (noun facets) | `plural_formation` `dat_pl_n` `gen_sg_s` `n_declension` |
| `plural_class` | `e` `umlaut_e` `er` `umlaut_er` `n` `en` `nen` (-in to -innen) `s` `zero` `umlaut` `irregular` |
| `register` | `informal` `neutral` `formal` |

## 1. The facet model (how rule-contexts are attached to exercises)

The engine never guesses rule tags. It derives them in two steps, so the taxonomy must be a **decision table over facets**.

**Step 1: facets.** Every token of the gap answer yields one or more *facets* (flat records):

| Gap token | Facet(s) produced |
|---|---|
| determiner (`det_type` def/indef/neg/poss/dem) | `{word_class: art, det_type, case, gn}` |
| adjective | `{word_class: adj, decl, case, gn}`; `decl` comes from `paradigms.yaml: adjective.after[det_type]` and the cell |
| noun, plural | `{word_class: noun, phenomenon: plural_formation, plural_class}`; plus `{word_class: noun, phenomenon: dat_pl_n}` if case is `dat` and the engine appended -n |
| noun, singular genitive, gender m/n, not n-declension | `{word_class: noun, phenomenon: gen_sg_s}` |
| noun with `n_decl: true`, singular, case akk/dat/gen | `{word_class: noun, phenomenon: n_declension, case}` (and **no** `gen_sg_s`) |
| noun, singular nominative (or f/akk/dat), no ending change | no facet (the token carries no diagnosable noun rule) |
| pronoun | `{word_class: pron, pron_type, case, person}` (personal, reflexive) or `{..., gn}` (relative, possessive, demonstrative; `gn` of the antecedent / possessed noun) |

A token may therefore yield 0, 1 or 2 facets. The mapping token -> facet(s) is also stored on the exercise (`exercise_rule_contexts.slots` = indexes of the answer tokens covered), so a wrong answer can be attributed to the right rule-context (wrong article but correct adjective ending hurts only the article RC).

**Step 2: rule-contexts.** Each rule-context in `taxonomy.yaml` has an `attrs` *pattern*. A facet **matches** an RC if for every key in `attrs` the facet has that key and its value equals the pattern value (or is in the pattern list). The loader resolves each facet to **exactly one** RC: the matching RC with the most keys in `attrs` (most specific). Two RCs with the same number of matching keys that both match some facet are a load-time error ("ambiguous decision table"). A facet that matches no RC is also an error when it can occur in any seed sentence or any frame (the loader enumerates all facets the paradigms can generate and reports the uncovered ones: this is the **coverage check**, see section 9).

An exercise is tagged with the set of RCs of its facets. The spec (or seed record) declares the expected set and the primary; the validator compares it with the derived set and rejects on mismatch.

---

## 2. `taxonomy.yaml`

Purpose: grammar topics (leaderboard topics), rules, rule-contexts. Synced into the `rule_contexts` table by `rake grammar:sync`.

```yaml
version: 1

topics:                          # "Grammatik-Themen": one leaderboard each when board: true
  - id: dativ                    # [a-z][a-z0-9_]{1,30}, unique
    title_de: "Dativ"
    position: 20                 # integer, display order
    board: true                  # has a per-topic leaderboard
  - id: adjektivendungen
    title_de: "Adjektivendungen"
    position: 30
    board: true
  - id: nomen
    title_de: "Nomen: Endungen und Plural"
    position: 40
    board: true

rules:                           # one rule = one coherent explanation (usually one rule card)
  - id: ART.DAT                  # [A-Z][A-Z0-9_.]*, unique, dotted for readability only
    topic: dativ                 # must exist in topics
    title_de: "Artikel im Dativ"
    cefr: A1                     # level where the rule is first taught
    position: 210
    rulecard: ART.DAT            # id of a card in rulecards/ (must exist)

rule_contexts:                   # THE atomic diagnosable unit; target 150-400
  - code: ART.DAT.M.DEF          # stable ID, unique, [A-Z][A-Z0-9_.]*
    rule: ART.DAT                # must exist in rules
    cefr: A1                     # difficulty level of THIS context (A1..C1)
    title_de: "Dativ, maskulin, bestimmter Artikel (dem)"
    difficulty_weight: 1.0       # float 0.5..3.0, used for mastery weighting and priors; NOT for points (points use cefr band)
    parent: ART.DAT              # a rule id or another RC code; back-off parent for sparse data (default: rule)
    prerequisites: [ART.NOM.M.DEF]          # RC codes (may be empty []); must be acyclic
    attrs: {word_class: art, det_type: def, case: dat, gn: m}   # facet pattern, section 1
    triggers: ["verb:geben", "verb:helfen", "prep:mit"]         # lexicon IDs that force this case; informative + used by the feedback note; "any" allowed
    confusions: [ART.AKK.M.DEF, ART.NOM.M.DEF]                   # RC codes learners typically mix up with; used by the selector for contrast drills
    active: true                 # optional, default true
```

Rules for the linguist:
- Granularity: one RC per distinct *(word_class, determiner/declension class, case, gn)* cell that is taught as its own thing, plus the noun phenomena. Do not split by trigger (verb/preposition) or by topic. Justify the count in `docs/04-grammar-notes.md`.
- `attrs` keys allowed: `word_class`, `det_type`, `decl`, `case`, `gn`, `pron_type`, `person`, `phenomenon`, `plural_class`. Values: scalar or list of scalars from the closed vocabularies.
- `cefr` of an RC must be >= `cefr` of its rule, and >= the max `cefr` of its prerequisites.
- Every RC must have a rule card that covers it (section 5).

---

## 3. `paradigms.yaml`

Purpose: complete inflection tables, the source of truth for answer keys (`Grammar::Inflector`). **Every cell is filled** unless the table says `null` is allowed. A cell is a string, or a list of strings when several variants are valid (first = preferred/displayed).

```yaml
version: 1

articles:                        # determiners that take the strong ("der-word"/"ein-word") paradigm
  def:                           # keyed by det_type
    lemma: der                   # engine lemma (token_info, stem logic). The CHIP shown is the nominative singular of the noun's gender (der/die/das), see "Chip rule"
    forms:
      nom: {m: der,  f: die,  n: das,  pl: die}
      akk: {m: den,  f: die,  n: das,  pl: die}
      dat: {m: dem,  f: der,  n: dem,  pl: den}
      gen: {m: des,  f: der,  n: des,  pl: der}
  indef:
    lemma: ein
    forms:                       # pl: null = no form (zero article); the engine then produces no determiner token
      nom: {m: ein,   f: eine, n: ein,   pl: null}
      akk: {m: einen, f: eine, n: ein,   pl: null}
      dat: {m: einem, f: einer, n: einem, pl: null}
      gen: {m: eines, f: einer, n: eines, pl: null}
  neg:
    lemma: kein
    forms:                       # kein has a plural: keine, keinen, keiner
      nom: {m: kein,   f: keine, n: kein,   pl: keine}
      akk: {m: keinen, f: keine, n: kein,   pl: keine}
      dat: {m: keinem, f: keiner, n: keinem, pl: keinen}
      gen: {m: keines, f: keiner, n: keines, pl: keiner}

possessives:                     # det_type: poss. Stem + ein-word endings, with explicit exceptions
  lemmas:                        # lemma = chip shown
    - {lemma: mein,  pronoun: ich}
    - {lemma: dein,  pronoun: du}
    - {lemma: sein,  pronoun: [er, es]}
    - {lemma: ihr,   pronoun: [sie_sg, sie_pl]}   # same lemma for her/their
    - {lemma: unser, pronoun: wir}
    - {lemma: euer,  pronoun: ihr_pl}
    - {lemma: Ihr,   pronoun: Sie}
  endings:                       # appended to the stem, like the ein-word table
    nom: {m: "",  f: e,  n: "",  pl: e}
    akk: {m: en,  f: e,  n: "",  pl: e}
    dat: {m: em,  f: er, n: em,  pl: en}
    gen: {m: es,  f: er, n: es,  pl: er}
  stem_changes:                  # before an ending that starts with a vowel
    euer: eur                    # euer -> eure, eurem ...
    unser: [unser, unsr]         # unsere (preferred) / unsre; unserem / unsrem  (variants allowed, first preferred)

demonstratives:                  # det_type: dem (der-words). One shared ending table + lemma list
  lemmas: [dieser, jener, jeder, welcher]   # mancher/solcher excluded on purpose (ambiguous adjective ending); jeder has no plural: list those in no_plural
  no_plural: [jeder]
  endings:
    nom: {m: er, f: e,  n: es, pl: e}
    akk: {m: en, f: e,  n: es, pl: e}
    dat: {m: em, f: er, n: em, pl: en}
    gen: {m: es, f: er, n: es, pl: er}   # des Tages -> dieses Tages (determiner takes -es; the noun carries -s/-es)
  extra: {alle: {pl_only: true}}   # alle + plural: alle neuen Kunden (der-word endings, pl only)

adjective:
  declensions:                   # ending appended to the adjective stem
    weak:
      nom: {m: e,  f: e,  n: e,  pl: en}
      akk: {m: en, f: e,  n: e,  pl: en}
      dat: {m: en, f: en, n: en, pl: en}
      gen: {m: en, f: en, n: en, pl: en}
    strong:
      nom: {m: er, f: e,  n: es, pl: e}
      akk: {m: en, f: e,  n: es, pl: e}
      dat: {m: em, f: er, n: em, pl: en}
      gen: {m: en, f: er, n: en, pl: er}
    mixed:
      nom: {m: er, f: e,  n: es, pl: en}
      akk: {m: en, f: e,  n: es, pl: en}
      dat: {m: en, f: en, n: en, pl: en}
      gen: {m: en, f: en, n: en, pl: en}
  after:                         # det_type -> declension used for the adjective facet
    def: weak
    dem: weak
    indef: mixed
    neg: mixed
    poss: mixed
    none: strong
  multiple_adjectives: parallel  # 2nd adjective takes the same ending (schöne neue Bücher). Only "parallel" is supported in v1.

pronouns:
  personal:                      # keyed by person; gen is optional (null allowed, rarely used)
    1sg:    {nom: ich,  akk: mich, dat: mir,    gen: meiner}
    2sg:    {nom: du,   akk: dich, dat: dir,    gen: deiner}
    3sg_m:  {nom: er,   akk: ihn,  dat: ihm,    gen: seiner}
    3sg_f:  {nom: sie,  akk: sie,  dat: ihr,    gen: ihrer}
    3sg_n:  {nom: es,   akk: es,   dat: ihm,    gen: seiner}
    1pl:    {nom: wir,  akk: uns,  dat: uns,    gen: unser}
    2pl:    {nom: ihr,  akk: euch, dat: euch,   gen: euer}
    3pl:    {nom: sie,  akk: sie,  dat: ihnen,  gen: ihrer}
    formal: {nom: Sie,  akk: Sie,  dat: Ihnen,  gen: Ihrer}
    # chip (lemma) shown for a personal pronoun = the nominative form (ich, du, er, ...)
  reflexive:                     # akk/dat only
    1sg:    {akk: mich, dat: mir}
    2sg:    {akk: dich, dat: dir}
    3sg_m:  {akk: sich, dat: sich}
    3sg_f:  {akk: sich, dat: sich}
    3sg_n:  {akk: sich, dat: sich}
    1pl:    {akk: uns,  dat: uns}
    2pl:    {akk: euch, dat: euch}
    3pl:    {akk: sich, dat: sich}
    formal: {akk: sich, dat: sich}
    # chip shown = the NOMINATIVE personal pronoun of the same person (ich, du, er, sie, es, wir, ihr, sie, Sie), never "sich" (A-38); engine lemma stays "sich"
  relative:                      # keyed by gn of the antecedent; chip shown = nom of the antecedent's gn (der/die/das; plural: die)
    m:  {nom: der, akk: den, dat: dem, gen: dessen}
    f:  {nom: die, akk: die, dat: der, gen: deren}
    n:  {nom: das, akk: das, dat: dem, gen: dessen}
    pl: {nom: die, akk: die, dat: denen, gen: deren}
  possessive:                    # stand-alone possessive pronouns: "Das Buch ist meins/meines"; keyed by lemma then case, gn
    mein:                        # one block per lemma in possessives.lemmas
      nom: {m: meiner, f: meine, n: [meins, meines], pl: meine}
      akk: {m: meinen, f: meine, n: [meins, meines], pl: meine}
      dat: {m: meinem, f: meiner, n: meinem, pl: meinen}
      gen: {m: meines, f: meiner, n: meines, pl: meiner}
    # ... dein, sein, ihr, unser, euer, Ihr (loader checks completeness)
  demonstrative:                 # stand-alone der/die/das as pronoun (Den kenne ich nicht.), chip = nom of gn (der/die/das; plural: die)
    m:  {nom: der, akk: den, dat: dem, gen: [dessen]}
    f:  {nom: die, akk: die, dat: der, gen: [deren]}
    n:  {nom: das, akk: das, dat: dem, gen: [dessen]}
    pl: {nom: die, akk: die, dat: denen, gen: [deren, derer]}

nouns:
  dat_pl_n:                      # rule applied by the engine to the plural form in the dative
    add: n
    except_endings: [n, s]       # plural already ending in -n or -s gets nothing
  n_declension:                  # for lexicon entries with n_decl: true
    suffix_after_e: n            # Kunde -> Kunden
    suffix_otherwise: en         # Student -> Studenten
    genitive_extra: {Name: Namens, Buchstabe: Buchstabens, Herz: Herzens}   # explicit exceptions (also allowed via lexicon overrides)
  plural_classes: [e, umlaut_e, er, umlaut_er, n, en, nen, s, zero, umlaut, irregular]   # must equal the closed vocabulary
```

Notes for the linguist:
- Cells that exist grammatically but are rare may carry variants (`[meins, meines]`). Mark archaic forms by omitting them; do not list forms learners should not produce.
- `pl: null` only in `articles.indef`. Anywhere else `null` is a load error.
- The loader enumerates every (det_type, case, gn) and checks coverage.

---

## 4. `lexicon.yaml`

Purpose: nouns, adjectives, verbs and prepositions (government data), plus function words for the typo-tolerance guard. Target: 500+ nouns, 150+ adjectives, 80 verbs, 40 prepositions, 300 function words.

```yaml
version: 1

nouns:
  - lemma: Besprechung            # unique together with gender (homographs: Band m/f/n need distinct `id`, see below)
    id: Besprechung               # optional; defaults to lemma; REQUIRED if the lemma occurs more than once
    gender: f                     # m | f | n
    plural: Besprechungen         # null only if singular_only
    plural_class: en              # plural_class vocabulary; null if singular_only
    gen_sg: [Besprechung]         # all valid genitive singular forms, first preferred. f: [lemma]. m/n: e.g. [Mannes, Manns]. Required.
    n_decl: false                 # weak masculine (Kunde, Student). If true, forms derive from paradigms.nouns.n_declension
    cefr: A2
    domains: [arbeit_meeting, buero]        # ids from topics.yaml (>= 1)
    register: [neutral, formal]             # allowed registers
    sem: [event, abstract]                  # semantic classes (closed list in section 8), >= 1
    plural_affinity: normal         # high | normal | low (REQUIRED, section 13): how natural a plural is without a quantifier
    singular_only: false            # optional: Wissen, Gesundheit -> no plural forms
    plural_only: false              # optional: Leute, Eltern
    overrides: {}                   # optional explicit forms: keys nom_sg akk_sg dat_sg gen_sg nom_pl akk_pl dat_pl gen_pl, values string or list
    adjectival: false               # optional: Angestellte/r style nouns; if true see section 4.1
  - lemma: Mann
    gender: m
    plural: Männer
    plural_class: umlaut_er
    gen_sg: [Mannes, Manns]
    n_decl: false
    cefr: A1
    domains: [alltag, gesellschaft]
    register: [informal, neutral, formal]
    sem: [person]
  - lemma: Kunde
    gender: m
    plural: Kunden
    plural_class: n
    gen_sg: [Kunden]
    n_decl: true
    cefr: A2
    domains: [arbeit_kunden, handel]
    register: [neutral, formal]
    sem: [person, role]
  - lemma: Kollegin
    gender: f
    plural: Kolleginnen
    plural_class: nen
    gen_sg: [Kollegin]
    n_decl: false
    cefr: A2
    domains: [arbeit_team]
    register: [informal, neutral]
    sem: [person, role]
  - lemma: Laptop
    gender: m
    plural: Laptops
    plural_class: s
    gen_sg: [Laptops]
    n_decl: false
    cefr: A2
    domains: [tech, arbeit_homeoffice]
    register: [informal, neutral]
    sem: [device, object]

adjectives:
  - lemma: klein
    cefr: A1
    domains: [alltag]
    register: [informal, neutral, formal]
    sem_fit: [any]                # list of noun sem classes it may modify, or [any]
    stem: null                    # optional: stem before an ending when it differs from the lemma
  - lemma: flexibel
    cefr: B1
    domains: [arbeit_homeoffice, arbeit_projekt]
    register: [neutral, formal]
    sem_fit: [abstract, event, role]
    stem: flexibl                 # flexible Arbeitszeiten
  - lemma: teuer
    cefr: A2
    domains: [geld, alltag]
    register: [informal, neutral]
    sem_fit: [object, device, service]
    stem: teur                    # ein teures Auto
  - lemma: hoch
    cefr: A2
    domains: [alltag, geld]
    register: [neutral]
    sem_fit: [abstract, object]
    stem: hoh                     # ein hohes Gehalt

verbs:                            # government data for triggers and for the feedback note
  - id: geben
    lemma: geben
    cefr: A1
    governs:                      # complement slots in order of the usual sentence
      - {case: dat, role: recipient}
      - {case: akk, role: theme}
  - id: helfen
    lemma: helfen
    cefr: A1
    governs:
      - {case: dat, role: person}
  - id: gedenken
    lemma: gedenken
    cefr: C1
    governs:
      - {case: gen, role: object}

prepositions:
  - id: mit
    lemma: mit
    cefr: A1
    governs: [dat]
  - id: für
    lemma: für
    cefr: A1
    governs: [akk]
  - id: in
    lemma: in
    cefr: A1
    governs: [akk, dat]
    two_way: true                 # Wechselpraeposition: akk = wohin?, dat = wo?
  - id: wegen
    lemma: wegen
    cefr: B1
    governs: [gen]
    note: "umgangssprachlich auch Dativ; der Generator darf nur Genitiv verlangen"

function_words:                   # closed-class and frequent words that are valid German words but not in nouns/adjectives
  [man, und, oder, aber, nicht, ich, du, er, sie, es, wir, ihr, den, dem, des, der, die, das, ein, eine, mit, für, in, auf, zu, von, bei]
  # The engine adds every form of every lexicon entry automatically; this list only needs the REST (min 300 words).
  # It exists so that a typed token such as "Man" is never forgiven as a typo of "Mann" (AC-4, AC-63, AC-64).
```

Optional noun key `verified: false` (EXTENSION): the gender/plural/genitive could not be confirmed against Duden/DWDS/Wiktionary in the build environment (compounds missing from the Wiktionary dump, or variable gender). Default is verified. The selector may down-weight such entries; they are still served.

### 4.1 Adjectival nouns (optional, B2/C1)

`adjectival: true` nouns (der Angestellte, die Angestellte, die Angestellten; der Deutsche) have no `plural`/`gen_sg`/`n_decl`; give `gender: m|f` and the engine inflects them with the adjective table (decl from the determiner). Their token yields an `adj` facet. If the linguist prefers to skip these in v1, omit them.

### 4.2 Constraints checked by the loader
- gender/plural/class consistent with `paradigms.nouns.plural_classes`; `umlaut_*` classes must actually change the stem vowel (checked by comparing lemma and plural);
- `gen_sg` non-empty; for `gender: f` it must equal `[lemma]`; for m/n it must end in `s`/`es`/`ns`/`ens` unless `n_decl: true`;
- every `domains` id exists in `topics.yaml`;
- `cefr` of a noun may not be below `cefr_min` of its first domain minus one level (soft warning, not an error);
- no lemma appears in both `nouns` and `function_words`.

---

## 5. `rulecards/*.yml`

One file per rule: `data/grammar/rulecards/<RULE_ID>.yml` (file name = `id` + `.yml`). Cards are loaded at boot (no DB table). Each RC must be covered by exactly one card; each rule's `rulecard` points here.

```yaml
version: 1
id: ART.DAT                       # = rules[].id (or any unique id; rules[].rulecard references it)
covers: ["ART.DAT.*"]             # RC codes or glob with * ; every RC must be covered by exactly one card
reviewed: false                   # AC-32 (reworded, design gate): ships false; the unreviewed state is visible in admin. true only after a native-speaker review (post-launch task)
reviewed_by: "nicht geprüft (KI-Entwurf, Muttersprachler-Prüfung nach dem Start)"   # free text; the reviewer's name once reviewed
reviewed_at: "2026-10-16"       # ISO date, QUOTED (safe_load rejects bare dates); date of the draft or of the review
title_de: "Der Dativ: Artikel"
variants:                         # graded explanations; the app shows the variant with the highest cefr_min <= learner level (at least one variant with cefr_min: A1 is required)
  - cefr_min: A1
    rule_de: "Wem gebe ich etwas? Die Person im Dativ ist oft das Ziel. Das Wort für diese Person steht im Dativ."
    table:                        # optional
      headers: ["", "Nominativ", "Dativ"]
      rows:
        - ["maskulin", "der Mann", "dem Mann"]
        - ["feminin",  "die Frau", "der Frau"]
        - ["neutral",  "das Kind", "dem Kind"]
        - ["Plural",   "die Kinder", "den Kindern"]
    examples:                     # >= 2 if no table; each has the full sentence with the target in **bold** markers
      - de: "Ich gebe **dem Mann** ein Buch."
      - de: "Ich helfe **der Frau**."
    mistake_de: "Fehler: Ich gebe den Mann ein Buch. Richtig: dem Mann."
    hook_de: "Wem? Was? Frage nach der Person."
  - cefr_min: B1
    rule_de: "Der Dativ steht bei Verben wie geben, helfen, danken, gehören und nach Präpositionen wie mit, bei, nach, von, zu."
    examples:
      - de: "Wir haben **dem Kunden** das Angebot geschickt."
      - de: "Sie arbeitet seit Jahren **mit der Abteilung** zusammen."
    mistake_de: "Häufiger Fehler: Akkusativ statt Dativ nach mit. Richtig: mit dem, mit der."
    hook_de: "mit, nach, bei, seit, von, zu, aus, gegenüber: immer Dativ."

error_patterns:                   # how to recognise a wrong answer and what to say; used by Content::FeedbackNote
  - id: akk_for_dat
    when:                         # facet patterns; `expected` is the facet of the expected token, `given` the facet(s) the typed token could be
      expected: {word_class: art, case: dat}
      given:    {word_class: art, case: akk}
    note_de: "Du hast „{given}“ geschrieben. Das ist Akkusativ. {trigger_de} Dann braucht man den Dativ: „{expected}“ ({gn_de})."
    cause_de: "Akkusativ statt Dativ"
  - id: nom_for_dat
    when:
      expected: {word_class: art, case: dat}
      given:    {word_class: art, case: nom}
    note_de: "„{given}“ ist Nominativ. {trigger_de} Hier steht der Dativ: „{expected}“ ({gn_de})."
    cause_de: "Nominativ statt Dativ"
  - id: wrong_gender_same_case
    when:
      expected: {word_class: art, case: dat}
      given:    {word_class: art, case: dat}     # right case, wrong gn
    note_de: "Der Kasus ist richtig (Dativ), aber das Wort „{word}“ ist {gn_de}. Dann ist der Artikel „{expected}“."
    cause_de: "Genus verwechselt"
  - id: missing_dat_pl_n
    when:
      expected: {word_class: noun, phenomenon: dat_pl_n}
      given:    {word_class: noun}              # typed noun equals the plural without -n
    note_de: "Im Dativ Plural bekommt das Nomen meistens ein -n: „{expected}“."
    cause_de: "Dativ-Plural-n vergessen"
```

Pattern facets (EXTENSION, added by the linguist): besides `word_class`, `case`, `gn`, `det_type`, `decl`, `plural_class` and `phenomenon`, a pattern may use
- `ending`: the inflection ending of the token (`e`, `en`, `em`, `er`, `es`, `n`, `s`, `zero`), for adjective and noun errors such as `-en` vs `-e`;
- `typed`: a relation between the typed token and the expected lemma, closed vocabulary `singular` (typed the singular), `plural_without_umlaut`, `plural_wrong_class`, `uninflected` (lemma unchanged), `wrong_ending`.
The loader treats unknown facet keys as an error. Both are optional; cards that do not use them are unaffected.

Template placeholders (German strings are filled by `Content::FeedbackNote`; all must be defined for every note):

| Placeholder | Content |
|---|---|
| `{given}` / `{expected}` | the typed token / the expected token (preferred variant) |
| `{word}` | the noun (or head word) of the gap, as in the sentence ("Mann") |
| `{trigger_de}` | from the exercise: e.g. "Nach „geben“ steht die Person im Dativ." (built from `trigger.text_de` of the seed/frame) |
| `{case_expected_de}` / `{case_given_de}` | "Nominativ", "Akkusativ", "Dativ", "Genitiv" |
| `{gn_expected_de}` / `{gn_given_de}`, alias `{gn_de}` = expected | "maskulin", "feminin", "neutral", "Plural" |
| `{det_type_de}` | "bestimmter Artikel", "unbestimmter Artikel", "Possessivartikel", ... |
| `{lemma}` | base form of the token |

#### Per-word explanations (`Content::WordExplainer`)

`error_patterns` yield ONE note per answer (the first wrong slot). Because every red word needs its own reason, `Content::WordExplainer` additionally produces one explanation per wrong slot (`explanations: [{slot, given, expected, text}]`, templates in `config/locales/de/explain.yml`). It is data driven, not pattern driven: the reading of the typed form comes from the inflector's reverse index (`Inflector#analyze`, all cells the form fits, e.g. `rote` = Nominativ/Akkusativ feminin; for nouns the paradigm cells via `noun_forms`), the need from the item (`token_info` facets, `gap`, the determiner token, `trigger`), and the ending rule from `paradigms.yaml` (`adjective.declensions`, `adjective.after`: whether the article shows the case or the adjective must, "wie bei der/dieser"). Rule-card `error_patterns` stay for the compatibility `note`. Every slot has a safe fallback ("„x“ stimmt hier nicht. Richtig: „y“."); word-count and order errors produce no explanations. For A1 learners (`learner_level: "A1"`) the wording uses only A1 words and drops the "auch:" readings and the lists of cells.

### 5.1 Government cards (`kind: government`) and `see_also`

The owner feedback "the case is decided by the VERB or preposition, the card must say WHY" adds a second kind of card. A **government card** explains which case a verb or preposition requires; it covers no rule-context (`covers: []`) and has no taxonomy rule. Three optional card keys:

| Key | Meaning |
|---|---|
| `kind: government` | marks a government card (absent = card of a rule-context). `covers` must be `[]`. |
| `lex: {case: dat, verbs: [ids], preps: [ids]}` | the lexicon words the card lists. Every id must exist in `lexicon.yaml` and govern `case` (`case` omitted = existence only, e.g. fixed verb + preposition, Wechselpräpositionen). Checked by `grammar:check` and `validate_all.py`; the word lists in the card texts are generated from the lexicon by `script/grammar/src/rulecards_gov_src.py`. |
| `see_also: [card ids]` | related cards. On a rule-context card it is the "Warum dieser Kasus?" pointer (first id = best match for the card's case); on a government card it is "Siehe auch". |

The ten government cards: `GOV.ERKENNEN` (Subjekt, Objekt, Prädikativ nach sein/werden/bleiben, Genitivattribut, Relativsatz), `GOV.VERB.AKK`, `GOV.VERB.DAT`, `GOV.VERB.DATAKK` (incl. dative reflexive pronouns), `GOV.VERB.GEN` (C1), `GOV.VERB.FEST` (verb + fixed preposition), `GOV.PREP.AKK` (incl. `bis`, `entlang`), `GOV.PREP.DAT`, `GOV.PREP.GEN`, `GOV.PREP.WECHSEL` (Wo?/Wohin? with the verb pairs liegen/legen, stehen/stellen, hängen/hängen, sitzen/setzen). Their `error_patterns` use only `art` and `pron` case confusions and are asked first by `Content::FeedbackNote` (the notes name the verb or preposition as the cause); form-specific patterns (gender, endings, noun phenomena) stay on the rule-context cards. All government-card notes obey the A1 word list.

### 5.2 `government.yaml`: trigger -> government card

`data/grammar/government.yaml` maps an exercise to its government card. Input: `trigger.kind`, `trigger.id` and the case of the exercise's gap (`gap.case`; for an Exercise row `trigger_key` = `kind:id`). Algorithm (`Grammar::Government`, mirrored in `validate_all.py`):

1. `overrides["<kind>:<id>"]` wins (constructions such as `relativsatz`, `sprechen_ueber`, `mangels`).
2. `verb`: gap nom -> `erkennen` (subject of `fehlen`, `gefallen`; predicate of `sein`); gen -> `verb_gen`; akk or dat -> `verb_dat_akk` if the lexicon verb governs both dat and akk, or if the gap is dative and the verb does not govern the dative itself (dative reflexive pronoun, e.g. `sich_waschen` + Körperteil); otherwise `verb_dat` / `verb_akk` (reflexive verbs with accusative `sich` -> `verb_akk`).
3. `prep`: `two_way` -> `prep_wechsel`; else by the case the preposition governs.
4. `construction` without override: `by_case` of the gap case (nom -> erkennen, akk -> verb_akk, dat -> verb_dat, gen -> erkennen).

`grammar:check` and `validate_all.py` fail when a seed or frame trigger resolves to no government card. The exercise's own `trigger.text_de` is the first line of the feedback panel ("Warum dieser Kasus?").

Colloquial case errors: the ART.GEN pattern `dat_for_gen` ("wegen dem Wetter" instead of "wegen des Wetters") keeps the neutral A1-safe note ("Viele sagen hier den Dativ, aber der Genitiv ist richtig"); the B1 card variant says explicitly that spoken German often uses the Dativ after "wegen" and "trotz" and that the Genitiv applies in written and formal texts. The checker still marks the Dativ answer as wrong (the grammar trainer teaches the standard).

If no pattern matches, the app falls back to generic German templates built from the facet difference (`config/locales/de.yml`), so patterns are an *improvement*, not a requirement. A1 cards and A1 notes must use only the A1 word list (see `a1_allowed_words.txt`, section 8) and max 15 words per sentence.

---

## 6. `topics.yaml` (content domains, registers, bans)

Purpose: the **content domains** used in generation specs and for variety (not to be confused with the grammar topics of `taxonomy.yaml`). Owned by the linguist, used by `Content::Spec`, `Content::Generators::*`, the `Cefr`/`Cliche` validators and the selector's domain rotation.

```yaml
version: 1

work_share_target: 0.40           # fraction of served exercises that should be work-related (selector soft target)

registers: [informal, neutral, formal]

domains:
  - id: arbeit_meeting            # [a-z][a-z0-9_]{1,40}, unique; referenced by lexicon/frames/seeds
    title_de: "Besprechungen"
    group: work                   # work | everyday | tech | health | money | mobility | admin | culture | society
    work_related: true
    cefr_min: A2                  # lowest learner/exercise level at which this domain is used
    weight: 1.5                   # relative frequency in rotation (>0)
    prompt_hint: "Realistic office situations: meetings, agendas, minutes, scheduling, video calls, hybrid teams."   # English or German; inserted into the Claude prompt
  - id: alltag
    title_de: "Alltag"
    group: everyday
    work_related: false
    cefr_min: A1
    weight: 1.0
    prompt_hint: "Everyday situations of adults: shopping online, flat-sharing, commuting, errands, hobbies."

vocab_ceiling:                    # lexicon CEFR allowed for words OUTSIDE the gap, by exercise cefr; gap lemmas may be at most one level above the learner level
  A1: A1
  A2: A2
  B1: B1
  B2: B2
  C1: C1
  gap_extra_levels: 1             # gap content words may be up to this many levels above the exercise cefr

cliche_policy:
  max_share: 0.03                 # max fraction of pool exercises per RC containing a cliche lemma
  lemmas: [Bahnhof, Apfel, Oma, Opa, Hund, Katze, Banane]          # allowed rarely, see max_share
  banned_frames:                  # regex on the normalised sentence, case-insensitive; matching candidates are rejected
    - "der hund beißt den mann"
    - "ich esse einen apfel"
  banned_topics: [Wetterbericht, Bahnhofsdurchsagen]   # free text, also passed to the LLM prompt

blocked_terms:                    # profanity / sensitive content filter (German); substring match on the normalised sentence; keep short and precise
  - "..."                         # the linguist fills with a vetted list (done inline in topics.yaml; no separate file was needed); the file may still be split into `blocked_terms_file: blocked_terms_de.txt`
```

---

## 7. `frames.yaml` (sentence frames; **extra deliverable, not in the original list**)

The offline `Content::Generators::Mock`, the frame-diversity rule (AC-20/21: `frame_id`) and the Claude prompts (frame hints) all need frames. They are small and linguistically owned, so they live in the data folder. Target (revision 2): every RC is reachable from **>= 12 distinct frames** (counted by the frame's allowed gap shapes, so one broad frame serves many RCs) from >= 2 domains; the shipped file has 539 frames. NP frames are **single-number** (section 10): one `gap.number`, one `number_cue`.

```yaml
version: 1
frames:
  - id: dat.schicken.work.sg.01   # unique, stable; used as exercises.frame_id (variety windows)
    text: "Wir schicken ___ {when} die Unterlagen{tail}."    # exactly one ___ (the gap); {name} placeholders are fixed-phrase slots
    slots:
      when: ["heute", "noch vor dem Wochenende", "bis Freitag"]   # list of fixed phrases the mock picks from (no inflection!)
      tail: {m: [", denn er ist sehr nett"], f: [", denn sie ist sehr nett"], n: [", denn es hat heute Zeit"]}   # keyed by the gap noun's gender (revision 2); forces the number
    gap:                          # the allowed gap shapes (the generator picks one concrete combination)
      type: np                    # np | pron
      case: dat
      number: sg                  # (revision 2) exactly ONE number per np frame; a sentence that fits both numbers is two frames
      det: [def, indef, poss, neg, dem]         # allowed det_type (none only valid with number: pl or singular_only mass nouns; engine checks)
      adj_count: [0, 1, 2]
      noun_sem: [person, role]    # noun must carry one of these sem classes
      noun_cefr_max: B1           # optional cap for the noun lemma
      adj_sem_ok: true            # adjectives are drawn from the lexicon with sem_fit matching the noun
    trigger:
      kind: verb                  # verb | prep | adj | construction
      id: schicken                # lexicon id
      text_de: "Bei „schicken“ steht die Person im Dativ."   # used as {trigger_de}
    number_cue: {kind: antecedent, slot: tail, forces: sg}   # (revision 2) how the sentence outside the gap forces the number, see below and section 10
    cefr: A2                      # frame level (frameBand in the tier formula)
    domains: [arbeit_projekt, arbeit_kunden]
    register: neutral
    case_locked: true             # true = the sentence admits only the declared case (no Wechselpraeposition ambiguity); false frames are rejected by the ambiguity validator unless they carry `direction: wo|wohin`
    direction: null               # wo | wohin | null  (for two_way prepositions)
  - id: pron.dat.helfen.01
    text: "Kannst du ___ bitte beim {what} helfen?"
    slots:
      what: ["Umzug", "Aufbau", "Ausfüllen des Formulars"]
    gap:
      type: pron
      pron_type: personal
      case: dat
      person: [1sg, 3sg_m, 3sg_f, 1pl]     # allowed persons
    trigger: {kind: verb, id: helfen, text_de: "Bei „helfen“ steht die Person im Dativ."}
    cefr: A1
    domains: [alltag]
    register: informal
    case_locked: true
```

EXTENSIONS to the frame format (added by the linguist, used in `frames.yaml`):
- `gap.nouns: [Lemma, ...]` is an optional explicit allow-list of noun lemmas (at least 5). It narrows `noun_sem`; when present it wins. It is used for frames whose sentence only makes sense with a few nouns (all `np` frames in the shipped file carry one).
- Keyed slots: a slot may be a mapping instead of a list. The key is the value of the gap property that selects the phrase: for `pron` frames the person (`1sg`, `2sg`, `3sg_m`, `3sg_f`, `3sg_n`, `1pl`, `2pl`, `3pl`, `formal`) or the `gn` (`m`, `f`, `n`, `pl`). Every allowed person/gn must have a key. This keeps verb forms and the antecedent consistent with the gap (`{v: {1sg: arbeite, 3sg_m: arbeitet}}`). Reserved keyed slot names: `pre` (context sentence), `v` (verb form), `s` (subject), `ant` (antecedent), `cl` (clause), `be` (copula form), `q` (question).
- `trigger.kind: construction` may use a free `id` (no lexicon lookup), e.g. `subjekt`, `genitivattribut`, `relativsatz`, `trennen`. Verbs that are not in the lexicon (the verb list is not exhaustive) use this kind.
- **Number forcing in frames (revision 2).** Every `np` frame has `gap.number` (a string, not a list) and `number_cue: {kind, text?, slot?, forces}`; every `pron` frame has `number_cue: {kind: fixed}`. Two shapes are used in the shipped file:
  - nominative gaps: `kind: verb_agreement`; the finite verb is written into `text` (`"Im Kühlschrank liegt ___ ."` for sg, `"... liegen ___ ."` for pl) and `number_cue.text` is that verb;
  - accusative, dative and genitive gaps: `kind: antecedent`, `slot: tail`. `text` contains `{tail}` and `slots.tail` is keyed by the **gender/number of the gap noun** (`m`, `f`, `n` for `number: sg`; `pl` for `number: pl`). Each option is a clause that refers back to the gap noun and agrees with it: from B1 a relative clause (`", der sehr wichtig ist"`, for an embedded clause with a trailing comma), at A1/A2 an extraposed anaphor clause (`", denn er ist sehr wichtig"`). The mock generator picks the option by `NOUNS[noun].gender`; the sentence is then number-forced by that clause alone.
  - Every pool noun has a tail for its gender (tails are validated per gender with the same positional rules as the seeds; nouns of a gender without a valid tail were removed from `gap.nouns`). Rules: the tail must come directly after the gap clause; no capitalised noun of the same gender and number elsewhere in the gap clause (competing antecedent), no second occurrence of the same pronoun in the gap clause, no noun between the gap and a relative clause. `script/grammar/validate_frames.py` expands every tail for every gender; `validate_numbers.py` checks the declared cue.
  - `number_cue.slot` is an extension of the architect's section 10.3 example (the cue text depends on the noun gender, so it lives in a slot). A loader that wants a single `text` can take the first option for the noun's gender.
  - **Mass nouns** (`singular_only` nouns, `det: [none]`, `adj_count: [1, 2]`) have their own frames (`*.mass.*`); `singular_only` nouns are never in a plural frame or in a frame that allows `indef`. Genitive plural without article (`strong.pl`) has its own frames (`ADJ.GEN.PL.STRONG`).
- Domain filter: a frame is eligible for an exercise domain when that domain is listed in `domains`; the loader may not apply the lexicon `domains` tag of the noun as a second filter.

Frame ids: `<case>.<skeleton>.<sg|pl|mass|strong.pl>.NN` for np frames (the skeleton is shared between the sg and pl variant; they count as two frames because they cover different RCs and carry different cues), `pron.*`, `refl.*`, `rel.*`, `poss.*`, `dem.*` for pronoun frames. The file is **generated** (`script/grammar/build_frames.py` from `src/frames_src.py`, `src/frames_np.py`, `src/frames_pron2.py`); edit the sources, not the YAML.

Pronoun frames: for `reflexive` and `relative` the person/gn is determined by the sentence (subject / antecedent). Frames then name them explicitly via `gap.person: 1sg` and the text must contain the matching subject; the loader cannot check this, the ambiguity validator and the second LLM pass do.

---

## 8. Other word lists (plain text, one entry per line, `#` comments)

| File | Owner | Purpose |
|---|---|---|
| `a1_allowed_words.txt` | linguist | AC-30: allowed vocabulary (lower-cased lemmas and inflected forms) for A1 feedback notes and A1 rule cards |
| `grammar_glossary.txt` | linguist | AC-30: allowed grammar terms (Kasus, Nominativ, Dativ, Artikel, Plural, ...) |
| `blocklist_de.txt` | linguist | (revision 2) display-name blocklist: one lower-case term per line, `#` comments with category headers `[b]` insult/vulgar, `[x]` extremism/violence, `[s]` sexual, `[r]` reserved/misleading names. Matching: normalise the name (lower-case, ä/ö/ü/ß -> a/o/u/ss, digit swaps 0 1 3 4 5 7 -> o i e a s t, drop everything that is not a-z) then substring match; a leading `=` means whole name or whole word only (avoids "Steam" for `=team`, "Sicherheitslücke" for `=lucke`). Entries are stored in normalised form. `validate_blocklist.py` checks the format and that no substring entry hits our own vocabulary |
| `number_cues.yaml` | linguist | (revision 2) cue vocabulary for the number-reading check, section 10.2; generated by `gen_number_cues.py` |
| `frame_coverage.yaml` | linguist (generated) | (round 2) per rule-context: `cefr`, `seeds`, `frames_total`, `frames_band`, `window`. `frames_band` counts the frames whose `cefr` is the RC's level or one above; `window = min(15, frames_band - 1)` is the largest frame-variety window the selector may use for that RC. Written by `validate_frames.py` (all 153 RCs have `frames_band >= 16` since the build phase; the script exits 1 otherwise). Also `texts` (distinct sentence texts per RC) and `capacity` = sum over frames of min(3, fresh distinct texts), i.e. the items the 15% per-frame share allows (target >= 24; the script exits 1 below that). |
| `number_test_cases.yaml` | linguist | (revision 2) shared fixtures for the number-reading check, section 9: `cases: [{sentence, case, number, gender, admitted, valid, note}]`. The Ruby `NumberCue` must reproduce `admitted` and `valid` for every case (port as a test). Generated by `gen_number_tests.py` |
| `sem_classes.txt` | linguist | closed list of noun semantic classes used by `sem`, `sem_fit`, `noun_sem` (e.g. person, role, object, device, event, abstract, place, document, service, organisation, food, vehicle, body, nature, money, time) |

---

## 9. `seed_sentences.yaml`

Purpose: the verified starter pool AND the golden test set (AC-10: the engine recomputes every `answers` list from `gap`; zero mismatches allowed). Target >= 400, every RC covered >= 2 times with different frames. Imported by `rake grammar:seed` as `exercises.source = "seed"`.

```yaml
version: 1
sentences:
  - id: seed.0001                         # unique, stable (becomes exercises.source_ref)
    sentence: "Ich gebe ___ ein Buch."    # exactly one "___"; punctuation and capitalisation as displayed
    gap:                                  # the structured gap spec (same shape as frames[].gap but all concrete)
      type: np
      case: dat
      number: sg
      det: {type: def}                    # {type: def|indef|neg|dem|poss|none, lemma: optional for poss/dem, e.g. {type: poss, lemma: mein}}
      adj: [klein]                        # 0..2 adjective lemmas (same ending, parallel)
      noun: Mann                          # lexicon id
    answers: ["dem kleinen Mann"]         # ALL valid full-gap strings; first = displayed. Verified against the engine
    chips: [Mann, klein, der]             # optional; default = the engine chips in answer order (det, adj..., noun); det chip = nominative singular of the noun's gender (die for Lampe). Any order is fine; the app scrambles at serve time
    rc: [ART.DAT.M.DEF, ADJ.DAT.M.WEAK]   # expected RC set derived from the facets (verified)
    primary: ART.DAT.M.DEF                # one of rc; the RC the item is "about" (drives points band, selection)
    trigger: {kind: verb, id: geben, text_de: "Bei „geben“ steht die Person (Empfänger) im Dativ."}
    cefr: A1
    domain: alltag
    register: neutral
    number_forced_by: {kind: fixed}        # (revision 2, mandatory) {kind: numeral|quantifier|coordination|verb_agreement|antecedent, text, forces: sg|pl} for np gaps, {kind: fixed} for pronoun gaps
    frame: dat.geben.alltag.sg.01         # (revision 2, mandatory) a frames.yaml id the seed conforms to, or the seed's own id (orphan seed, never shared)
    lemmas: [geben, Buch]                 # other lexicon lemmas/ids appearing in the sentence (for dedup and lemma windows); gap lemmas are added automatically
    notes: "Beispiel aus dem Briefing."   # optional, free text, not shown to learners
  - id: seed.0002
    sentence: "Wir schicken ___ heute den Vertrag."
    gap: {type: np, case: dat, number: sg, det: {type: def}, adj: [neu], noun: Kunde}
    answers: ["dem neuen Kunden"]
    rc: [ART.DAT.M.DEF, ADJ.DAT.M.WEAK, NOUN.NDECL.DAT]
    primary: NOUN.NDECL.DAT
    trigger: {kind: verb, id: schicken, text_de: "Bei „schicken“ steht die Person im Dativ."}
    cefr: B1
    domain: arbeit_kunden
    register: neutral
    frame: dat.schicken.work.01
    lemmas: [schicken, Vertrag]
  - id: seed.0003
    sentence: "Kannst du ___ bitte beim Umzug helfen?"
    gap: {type: pron, pron_type: personal, person: 1sg, case: dat}
    answers: ["mir"]
    chips: [ich]
    rc: [PRON.PERS.DAT.1SG]
    primary: PRON.PERS.DAT.1SG
    trigger: {kind: verb, id: helfen, text_de: "Bei „helfen“ steht die Person im Dativ."}
    cefr: A1
    domain: alltag
    register: informal
    frame: pron.dat.helfen.01
    lemmas: [helfen, Umzug]
  - id: seed.0004
    sentence: "Die Kundin, ___ Vertrag Ende Mai ausläuft, hat angerufen."
    gap: {type: pron, pron_type: relative, gn: f, case: gen}
    answers: ["deren"]
    chips: [die]                          # nominative of the antecedent's gender (feminine)
    rc: [PRON.REL.GEN.F]
    primary: PRON.REL.GEN.F
    trigger: {kind: construction, id: relativsatz_genitiv, text_de: "Der Vertrag gehört der Kundin: Genitiv, feminin: „deren“."}
    cefr: B2
    domain: arbeit_kunden
    register: formal
    lemmas: [Kundin, Vertrag, auslaufen, anrufen]
  - id: seed.0005
    sentence: "Die Teamleiterin dankt ___ für die schnelle Hilfe."
    gap: {type: np, case: dat, number: pl, det: {type: def}, adj: [neu], noun: Kollegin}
    answers: ["den neuen Kolleginnen"]
    rc: [ART.DAT.PL.DEF, ADJ.DAT.PL.WEAK, NOUN.PL.NEN]
    primary: ADJ.DAT.PL.WEAK
    trigger: {kind: verb, id: danken, text_de: "Bei „danken“ steht die Person im Dativ."}
    cefr: B1
    domain: arbeit_team
    register: neutral
    lemmas: [Teamleiterin, danken, Hilfe]
  - id: seed.0006
    sentence: "Wegen ___ musste der Termin verschoben werden."
    gap: {type: np, case: gen, number: sg, det: {type: def}, adj: [technisch], noun: Störung}
    answers: ["der technischen Störung"]
    rc: [ART.GEN.F.DEF, ADJ.GEN.F.WEAK]
    primary: ART.GEN.F.DEF
    trigger: {kind: prep, id: wegen, text_de: "Nach „wegen“ steht der Genitiv."}
    cefr: B2
    domain: arbeit_meeting
    register: formal
    lemmas: [Termin, verschieben]
```

The RC codes in the examples (`PRON.PERS.DAT.1SG`, `NOUN.NDECL.DAT`, ...) are illustrative; the linguist's taxonomy decides the real codes. Everything else (shape, verification semantics) is binding.

Binding semantics:
- **Number is forced (revision 2).** For every `np` gap the sentence outside the gap admits exactly one grammatical number (`gap.number`); there is no number cue on the chips. `number_forced_by` names the cue (`text` is the cue word as it stands in the sentence: `zwei`, `viele`, `sind`, `haben`, or the verb of the following relative/anaphor clause). Detection rules (see `script/grammar/numcheck.py`, shared fixtures in `number_test_cases.yaml`): (1) a numeral/quantifier/`beide` directly before the gap (round 2: `alle`/`beide` directly after an accusative gap as well; `keine`/`kein` is never a cue); (2) for nominative gaps the finite verb of the gap clause (subject agreement; for sub-clauses and relative clauses the last listed verb form is taken); (3) the clause directly after the gap clause when it starts with a relative pronoun (verb-final) or with `denn/und/aber/doch` + `er/sie/es` (verb-second), with `weil/da/sodass/obwohl` + `er/sie/es` (verb-final), or a following sentence that starts with `er/sie/es` (round 2) and its verb form agrees with the gap noun (`er`/`der` + sg verb: masculine, `sie`/`die` + sg verb: feminine, `es`/`das` + sg verb: neuter, `sie`/`die` + pl verb: plural). Rejected readings: a noun between the gap and a relative clause; a capitalised noun with the same gender and number in the gap clause (competing antecedent); the tail pronoun also occurring in the gap clause; cues that force different numbers. `ist`/`hat` after a separate subject is never a cue for a non-nominative gap. A deliberately conservative rule set: the Ruby `NumberCue` must implement the same positional rules, not a plain token scan (a main-clause verb such as `sind` would otherwise be taken as a cue for an object gap).
- **Frames of seeds (revision 2).** `frame` names a `frames.yaml` id when the seed conforms to that frame: same `trigger.kind` + `trigger.id`, same case, shape inside the frame's `gap` (number, determiner type, adjective count, pronoun person/gn; the noun is in the pool or belongs to a semantic class the pool covers), same kind of `number_cue`. Seeds that conform to no frame carry their own id (the previous default) so they never share a frame. The bank is balanced so that no frame produces more than 15% of an RC's seeds (rounded down, at least one seed). `grammar:check` must verify conformance and the share rule (`validate_numbers.py` is the reference). A derived `llm:` family (section 10.4) is for generated items only.
- **Rendered text (round 2).** The sentence never has a space before `. , ! ? ; :`, also not after the gap (`Kommst du heute zu ___?`); `validate_seeds.py` and `validate_frames.py` reject `___ ?`. The `sentence` may have more than one sentence (a preamble, or a following sentence with the anaphor).
- `answers` must equal `Grammar::Inflector#inflect(gap).variants` as a set (order: first = preferred). A seed with extra or missing variants fails the load.
- Pronoun and relative-pronoun answers consist of one token. `chips` are mandatory for pronouns (the chip is the lemma the learner sees: the nominative personal pronoun of the answer's own person for personal AND reflexive (`ich` for mich/mir, `er` for ihn/ihm and for reflexive sich of a masculine subject, `Sie` for Ihnen; never `sich`), `der`/`die`/`das` (nominative of the antecedent's gender; plural referent: `die`) for relative and demonstrative, `mein`/`meine` (nominative singular of the referent's gender) for possessive pronouns).
- **Chip rule (owner decision A-37).** The determiner chip is always the plain nominative singular citation form that matches the noun's own gender, never an inflected or gender-neutral stand-in: `der/die/das`, `ein/eine/ein`, `kein/keine/kein`, `mein/meine/mein` (likewise dein, sein, ihr, unser, euer -> `eure`, Ihr), `dieser/diese/dieses`, `jeder/jede/jedes`, `welcher/welche/welches`. Plural gaps keep the singular chip of the noun's gender (`die` for Lampe; no number cue). Zero article: no determiner chip. Adjective and noun chips stay bare lemmas. Personal and reflexive pronoun chips follow A-38: the nominative personal pronoun of the gap form's person (`validate_all.py` checks it). `token_info.lemma` and the checker are unaffected; `validate_all.py` and `exercises:rechip` enforce the rule.
- Possessive pronoun gaps (EXTENSION): `gap: {type: pron, pron_type: possessive, lemma: mein, gn: m, case: nom}`; `lemma` is the possessor (`mein`, `dein`, `sein`, `ihr`, `unser`, `euer`, `Ihr`) and `gn` is the gender/number of the possessed thing (the word the pronoun stands for). The answer is e.g. `meiner`; the chip is `mein`.
- Plural gaps: the chip for the noun is the **singular lemma** (`Kollegin`), the learner must produce the plural; the determiner chip is the singular citation form of the noun's gender.
- A gap with `det: {type: none}` is only valid for plural or `singular_only` mass nouns; the engine rejects other combinations.
- The sentence must contain no second `___`; punctuation after the gap stays in the sentence (the learner types the gap content only).
- Ambiguity: if another case would also produce a grammatical sentence, either list the extra answer in `answers` or do not use the sentence (set `case_locked` semantics in the frame / explain in `notes`).

---

## 10. Number-forcing and frame assignment (added in revision 2, design gate)

### 10.1 Rule: exactly one number reading
Owner decision: a gap may only be used if the grammatical number of the gap content is **forced by the sentence outside the gap**. The chips never carry a number cue (noun chips are always the singular lemma; the learner derives the plural from context). If the sentence would also be grammatical with the other number, the item is ambiguous and is rejected by the `Ambiguity` validator (architecture section 6.7 and 13.1).

Number cues (the cue text must stand **outside** the gap):

| `kind` | Meaning | Examples |
|---|---|---|
| `verb_agreement` | a finite verb whose form is only valid with one number | "Die ___ **sind** bereit." (pl), "Das ___ **ist** neu." (sg) |
| `numeral` | cardinal number or number word before the gap or after it | "Wir haben **zwei** ___ eingeladen." (pl) |
| `quantifier` | quantifier/determiner outside the gap that selects a number | "**Viele** ___ ...", "**jeder** ... " when it stands outside the NP, "**ein paar**" |
| `antecedent` | relative or demonstrative pronoun whose number is fixed by its antecedent in the sentence | "Die Kollegen, ___ ich helfe, ..." (relative pronoun: pl) |
| `coordination` | "beide", "sowohl ... als auch", reciprocal contexts | "Wir danken **beiden** ..." |
| `fixed` | the person/number is a property of the pronoun (personal, reflexive) | only for `type: pron` with `person` |

Unambiguity caveats the linguist must respect: a verb form such as `sind`/`haben`/`werden` with a plural subject is a cue, but `ist`/`hat` after a **separate** subject is not a cue for the gap if the gap is not the subject; the cue must bear on the gap's own noun phrase (subject agreement for subject gaps; for object gaps use a numeral, quantifier, apposition or a following relative clause/anaphor that agrees with the gap noun: "Wir haben **zwei** neue ___ eingestellt, die schon **arbeiten**").

### 10.2 `number_cues.yaml` (linguist deliverable; the real file is `data/grammar/number_cues.yaml`, generated by `script/grammar/gen_number_cues.py`)
Abbreviated (the real verb lists are much longer):
```yaml
version: 1
verb_agreement:                 # 3rd person finite verbs; sg and pl lists are disjoint
  sg: [ist, hat, wird, kann, muss, ...]
  pl: [sind, haben, werden, koennen, ...]
  ambiguous_forms: []           # forms valid for both numbers; never a cue
numerals:
  sg: [ein, eine, einen, einem, einer, eines, eins]
  pl: [zwei, drei, ..., zwölf, hundert, tausend]
quantifiers:
  sg: [jeder, jede, jedes, jedem, jeden, jener]      # kein/keine are AMBIGUOUS and must not be listed
  pl: [viele, vielen, einige, einigen, mehrere, mehreren, wenige, wenigen, zahlreiche, zahlreichen, ein paar, etliche, etlichen, sämtliche, alle, allen]
coordination:
  pl: [beide, beiden]
antecedent_markers:             # a DICT, not a list
  relative:     {m: der, f: die, n: das, pl: die}
  personal:     {m: er, f: sie, n: es, pl: sie}
  conjunctions: [denn, und, aber, weil, da, doch, sodass, obwohl]
```
Rules: every listed form is lower-case surface text. `Content::NumberCue` (Ruby, `lib/content/number_cue.rb`) and `script/grammar/numcheck.py` (Python) implement the **same positional algorithm** below; `data/grammar/number_test_cases.yaml` is THE shared fixture and the Ruby test must load it. The scripts in `script/grammar/` must be path-independent (resolve `data/grammar/` from `__file__`, not from the current directory), so `grammar:check` can call them from the Rails root. The lists are intentionally conservative; when in doubt, leave the form out.

**Algorithm (positional, round 2).** `Content::NumberCue.admits(sentence_outside_gap, case:, gender:) -> Set` (the gap noun's case and grammatical gender are known from the exercise; `sentence_outside_gap` is the sentence with the gap replaced by `___`). It starts with `{sg, pl}` and intersects the set with every cue that **bears on the gap**; a cue elsewhere in the sentence is ignored:
1. **Adjacent cue.** (Round 2: for `case: akk` the token directly **after** the gap counts as well when it is `alle` or `beide`, e.g. `Wir kennen ___ alle.` -> `pl`.) The token directly before the `___` (lower-cased) is checked against `numerals` and `quantifiers` (`ein paar` is a two-token entry). Hit in `.sg` -> `{sg}`, in `.pl` or `coordination.pl` -> `{pl}`. `kein`/`keine` are **ambiguous** (`keine Frau` / `keine Frauen`) and never count as a cue (the linguist removes them from `quantifiers.sg`; if still present the loader ignores them and `grammar:check` warns).
2. **Nominative gaps: the finite verb of the gap clause.** For `case: nom` the gap is the subject, so the first finite verb of **its own clause** agrees with it. Position depends on the clause type: main clause (V2) = the first token after the gap (or after a pre-gap element when the gap is not first); subordinate clause (starts with a conjunction such as `dass`, `weil`, `wenn`, `ob`, or a relative pronoun) = the **last** token of that clause (verb-final; with a separable or compound verb group the finite auxiliary stands last). The verb form is looked up in `verb_agreement.sg/pl`; forms in `ambiguous_forms` or unknown forms give no cue. Non-nominative gaps do **not** use verb agreement (the verb agrees with another noun).
3. **Clause after the gap (relative clause or anaphor).** (Round 2: a directly following **sentence** that starts with `er`/`sie`/`es` counts as the clause after the gap clause, e.g. `Ich nehme ___ mit. Er ist groß.`; the same agreement and competing-antecedent rules apply, and `obwohl` is a verb-final conjunction like `weil`.) If the text right after the gap clause begins with a relative pronoun matching the gap noun (`antecedent_markers.relative`: `{m: der, f: die, n: das, pl: die}`) or a personal pronoun (`antecedent_markers.personal`; also after `antecedent_markers.conjunctions`), the pronoun together with the finite verb of that clause must agree with the gap noun: `sg` is admitted only if the pronoun equals the entry for the gap's `gender` **and** the verb is an sg form; `pl` only if the pronoun is the `pl` entry **and** the verb is a pl form. Both the pronoun and the verb must be consistent, otherwise this cue yields no restriction (never a guess).
4. **Competing antecedent.** If another noun stands between the gap and the pronoun of step 3, and that noun could be the antecedent (same gender/number as the pronoun, looked up in a **noun-form index** built from the lexicon: surface form -> {gender, number, case}), the cue is discarded as unreliable and the item fails unless another cue (1 or 2) decides. Example: `Wir danken ___ des Chefs, die ...` is rejected because `Chefs` competes.
5. The result is the intersection. Empty (contradicting cues) is a lexicon/data error and fails loudly. A full set `{sg, pl}` means the sentence is ambiguous and the `Ambiguity` validator rejects it.

**Fixture.** `data/grammar/number_test_cases.yaml` (linguist-owned; fields `sentence`, `case`, `number`, `gender`, `admitted`, `valid`, `note`) is **THE** shared fixture: the Ruby test `test/lib/number_cue_test.rb` **must load it** and, for each row, assert `NumberCue.admits(sentence, case:, gender:) == admitted` and that rows with `valid: false` are rejected by the validator. The Python checker `script/grammar/numcheck.py` (same algorithm, used by `grammar:check` before Rails exists) passes the same file; if the two disagree the fixture wins and both implementations are fixed. No hand-written duplicate cases in Ruby.

### 10.3 Declaring the cue
- **Frames** (`frames.yaml`): every NP-gap frame has exactly one `gap.number` (not a list any more; one frame = one number reading) and a `number_cue`:
```yaml
  - id: dat.schicken.work.pl.01
    text: "Wir schicken ___ heute die Unterlagen, die schon **bereit sind**."   # (illustrative; use plain text without markup in the real file)
    gap: {type: np, case: dat, number: pl, det: [def, none], adj_count: [0, 1], noun_sem: [person, role]}
    number_cue: {kind: verb_agreement, text: "sind", forces: pl}
```
  If a frame is meant for both numbers, write **two frames** (one per number) with different cues. Broad cross-RC frames (10.5) stay valid because the cue does not depend on the RC.
- **Seeds** (`seed_sentences.yaml`): every NP gap gets `number_forced_by: {kind: numeral, text: "zwei", forces: pl}`; pronoun gaps use `{kind: fixed}`. Seeds such as `seed.0005` ("Die Teamleiterin dankt ___ für die schnelle Hilfe.", answer "den neuen Kolleginnen") are **invalid** as they stand because the singular "der neuen Kollegin" fits too; fix by adding a cue ("Die Teamleiterin dankt ___ , die letzte Woche so viel geholfen **haben**.").
- Validation (`grammar:check` and the pool test): `NumberCue.admits(sentence_outside_gap, case:, gender:)` must equal `{gap.number}`; the declared `number_cue.text` must occur outside the gap, its form must be in `number_cues.yaml` under the declared `forces` number, and the alternative answer (gap number flipped, same lemmas, same case and determiner type) must be flagged as inadmissible. Cases where flipping the number yields an identical string (e.g. nominative/accusative forms identical across numbers) are still checked on the reading, not on the string.

### 10.4 Frame assignment for generated items
- `frames.yaml` is the catalogue of **prompt skeletons** as well as mock templates. The Claude generator receives one frame (text, slot examples, trigger, number cue, gap constraints) per request and must echo `frame_id`.
- A candidate conforming to its frame (same trigger id, same gap case, shape within `gap`, same number cue kind) keeps that `frame_id`. A candidate that deviates but passes all validators is assigned a derived family `llm:<trigger.kind>:<trigger.id>:<case>`. A candidate without a trigger is rejected.
- Seeds carry `frame` (existing field); the default `frame = id` is no longer allowed for seeds that belong to a frame family (each seed names its frame so the variety windows work).

### 10.5 Frame targets
- **At least 12 distinct `frame` ids per rule-context** across `frames.yaml` (counting seeds' `frame` too). Reach it with **broad cross-RC frames**: one frame text with a wide `gap` (several cases/determiner types/adjective counts) serves all RCs whose facets it can produce, so the linguist writes ~150 broad frames rather than 12 per RC. The loader counts, per RC, the frames whose allowed gap shapes can produce a facet of that RC (using the Inflector), and warns below 12 (error once the content pass is declared finished).
- Round 2: the count that matters for the selector is the **band count**: frames whose `cefr` is the RC's level or one above (`frame_coverage.yaml`, written by `validate_frames.py`). Target 16 (so the variety window of 15 fits); every RC reaches it (build phase), and `capacity >= 24` so a 20-item mock fits under the 15% share. RCs below 16 get `window = min(15, frames_band - 1)` in `frame_coverage.yaml`; the selector must use that value instead of a fixed 15.
- No frame may produce more than 15% of an RC's seeds.

---

## 11. Cross-reference and coverage checks (`bin/rails grammar:check`)

1. All ids referenced exist: rules -> topics, RC -> rule, RC prerequisites/parent/confusions -> RC or rule, rules -> rulecard, lexicon domains -> topics, seeds -> RC/domain/lexicon ids/frames, frames -> domains/trigger ids.
2. Prerequisite graph is acyclic; RC cefr >= max(prerequisite cefr).
3. Decision table: no ambiguous RC pairs; every facet that the paradigms + lexicon can produce resolves to exactly one RC (uncovered facets listed).
4. Paradigms complete (all case x gn cells filled, `null` only in `articles.indef.pl`).
5. Every RC covered by exactly one reviewed rule card with a title, `rule_de` and a table or >= 2 examples (AC-32).
6. Every seed: engine variants == `answers`; derived RC set == `rc`; `primary` in `rc`; one `___`; chips lemmas exist; `cefr` ordering sane (A1 seeds contain only A1 gap lexicon, outside-gap `lemmas` <= `vocab_ceiling`).
7. Every RC has >= 2 seeds with different `frame` values and >= 3 frames (warning only until the content pass is finished).
8. A1 rule-card variants and A1 notes only use `a1_allowed_words.txt` + `grammar_glossary.txt`, <= 15 words per sentence (AC-30).
9. No seed matches `cliche_policy.banned_frames` or `blocked_terms`.
10. (rev 2) Number reading: every NP-gap seed and frame has exactly one number reading as defined in section 10 (`NumberCue.admits == {gap.number}`); every RC has >= 12 distinct frame ids available (warning until the content pass is finished).
11. (rev 2) Rule cards may carry `reviewed: false`; `grammar:check` warns (does not fail) and the admin list flags them (AC-32 reworded).
12. (rev 4) Government cards (section 5.1): `covers: []`, `lex` words exist and govern the stated case, `see_also` ids exist; every seed and frame trigger resolves to a government card (section 5.2).

## 12. Additions of the real-life shift

- `regional.yaml`: `version`, `entries[] {word, region, meaning_de, register}`; generated by `script/grammar/build_regional.py` from `src/regional.txt`. Words are standard Hochdeutsch spelling; dialect spellings are denied by `validate_all.py` and `Grammar::Regional::DIALECT_SPELLINGS`.
- `tail_clauses.yaml`: optional key `life_sems` (classes for which the real-life frame bank uses the clause). Tone (pos/neg/any) is applied by the frame generator and is not exported.
- `frames.yaml`: unchanged schema; new frames use `register: informal` and the new domain ids.

## 13. Plural naturalness (`plural_affinity`)

Owner feedback 2026-10: the gap held "den Chefs" in "Heute antworten wir ___ per E-Mail, denn sie haben viel Erfahrung." A plural was forced only by the verb, but a boss is normally ONE person, so the sentence sounds odd.

**Field.** Every noun in `lexicon.yaml` has `plural_affinity` (required, written by `build_lexicon.py` from `script/grammar/plural_affinity.py`):

| value | meaning | examples |
|---|---|---|
| `high` | naturally appears in groups; the usual number cue is enough | Kollegen, Kinder, Freunde, Kunden, Gäste, Nachbarn, Studenten, Mieter, Schuhe, Unterlagen, Hausaufgaben, Augen, Vögel (animals and `plural_only` nouns default to `high`) |
| `normal` (default) | plural is as natural as the singular | Bücher, Termine, Fragen, E-Mails, Probleme, Lehrer, Lampen, Häuser, Wohnungen |
| `low` | individuating role or object normally thought of as ONE | Chef(in), Geschäftsführer(in), Teamleiter(in), Vermieter(in), Arzt/Ärztin, Anwalt, Hausmeister, Bürgermeister, Direktor(in), Mutter, Vater, Bruder, Schwester, Großeltern-Rollen, Partner(in), Sofa, Kühlschrank, Waschmaschine, Heizung, Wohnzimmer, Keller, Kantine, Kopf, Rücken |

Judgement calls: Lehrer(in), Tochter/Sohn, Haus, Wohnung, Büro, Auto, Bett, Fernseher, Staubsauger, Briefkasten stay `normal` ("die Häuser in der Straße", "mehrere Fernseher im Haushalt" are ordinary); Bruder/Schwester are `low` because the family context individuates them ("meine Brüder" needs "beide/alle drei").

**Rule.** A PLURAL np gap (`gap.number: pl`) of a `low` noun is allowed only if the sentence outside the gap contains an explicit plural cue: a numeral (`zwei`, `drei`, ...) or a quantifier (`viele`, `mehrere`, `einige`, `alle`, `beide`, `manche`, `zahlreiche`, ...), listed in `plural_cues.yaml` (generated by `gen_plural_cues.py`). Verb agreement (`sie haben`), pronouns and tail clauses never count. The cue must quantify the gap noun: it stands in the gap's own clause and is followed by the gap (or only lowercase words before it), never by another noun ("zwei Termine mit ___" does not count); behind the gap only a floating `alle`/`beide` directly after it or after one verb counts ("Wir kennen ___ alle", "Die ___ sind alle da"), not "für alle". Singular gaps of a low noun are fine everywhere; `high` and `normal` nouns keep the number-forcing rules of section 10.

**Implementations** (same algorithm, shared fixture `plural_cue_cases.yaml`): `script/grammar/pluralcue.py`, `Grammar::PluralCue` (`lib/grammar/plural_cue.rb`).

**Where it applies.**
- Seeds: `seedlib.S` drops a violating seed (its id slot stays unused, `SeedLoader` retires it) unless the sentence was fixed by hand; `validate_all.py` fails on any remaining violation.
- Frames: a plural frame whose text has no explicit cue lists no low noun (`build_frames.py` prunes `gap.nouns`; `Grammar::GapEnumerator.frame_nouns` filters the same way for `noun_sem` pools via `Frame#plural_cue?`). Slot options are not counted as cues.
- Mock generator: only frame nouns above; additionally `Plausibility#plural_problem` on the composed sentence.
- `Content::Validators::Plausibility`: rejects mock AND claude candidates with reason `plural_unnatural` (noun looked up by `gap.noun`). Seeds are exempt (swept by the tests).
- Claude prompt: system rule "Plural only for things that naturally come in groups ..." plus a per-frame line for plural frames. The numbers/ambiguity validators are unchanged.
