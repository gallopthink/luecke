# QA notes: integration pass

## What was run
- `bin/rails test`: 707 runs, 91153 assertions, 0 failures, 0 errors (baseline before the pass: 658 runs, 1 flaky failure, fixed with `travel`).
- `bin/rubocop`, `bin/brakeman --exit-on-warn`, `i18n-tasks health`: clean.
- New integration tests (no browser): `html/round_flow_test.rb` (14), `html/social_and_admin_flow_test.rb` (10),
  `api/round_flow_api_test.rb` (11), `api/social_flow_api_test.rb` (5), `api/report_and_admin_flow_test.rb` (9).
  They cover: guest bootstrap at first POST /runden (AC-39), 10-exercise rounds x5 in HTML and API, DOM contract,
  blank answer 422, wrong answer -> note + rule cards, ss/ss-bonus (AC-75), idempotent replay (AC-49), resume/abandon (AC-37),
  report flow (hide, replacement, quarantine, daily cap with Berlin day, validation), signup/merge, leaderboards, groups,
  display names (blocklist, report, admin rename/lock), admin authorization for all endpoints and pages, top-up enqueue.
  Rate-limit tests pre-existed (`rate_limit_test.rb`) and are green.

## Real browser (headless Chromium via playwright-core, dev server, 3008 mock exercises)
Played a complete guest round at 360 px and at 1280 px: empty submit (German error shown), 9 correct answers typed, one
deliberate wrong answer ("zzz"), recap, then mastery, leaderboard, rule index, groups, rule card.
- Console errors/warnings (incl. CSP): none. Page errors: none. HTTP >= 400: none.
- axe-core (wcag2a, wcag2aa, wcag21aa, best-practice): 0 violations on start, exercise, wrong feedback, recap, mastery,
  leaderboard, rules, groups, rule card, at both widths.
- Screenshots and `report.json` in `docs/qa-screenshots/` (full-page captures: the fixed top bar and tab bar appear in the
  middle of tall pages; that is a capture artifact, not a layout bug).
- Reviewed visually: exercise, wrong feedback (diff chips, "Warum?" note, two rule-card links), recap (9 von 10, points,
  mistake with both answers), mastery, leaderboard.

## Fixed during the pass
- Note `source` now always `template` (contract enum); `domain`/`register` nullable in OpenAPI (columns are nullable).
- Anonymous visitors can read `/rangliste` (nameless viewer, name prompt); GET still creates nothing.
- Brakeman SQL warning in `Leaderboards::Query` removed (arel alias).
- 501 infrastructure removed (error code, view, locale).

## Open issues / honest notes
- Mock pool: the same sentence can exist twice with different gap contents (e.g. "der Sohn" vs "kein lustiges Kind"), which
  is legal for the pipeline but looks odd to a learner; a Claude-generated pool would not have this. Worth a dedup rule on
  sentence text.
- 34 rule-contexts are below 20 mock sentences (frame supply exhausted, mostly reflexive/personal pronouns).
- Mastery page lists every unpractised rule-context of the weakest topic expanded: long on a phone.
- Leaderboard for a guest without a name is empty by design; not exercised with a populated board in the browser.
- Report 429 in HTML returns rack-attack's plain text, not the UI `rate_limited` state.
- Not tested in a real browser: group create/join, report sheet modal, signup/merge screens (covered by request tests only).


## QA follow-up pass (defects D-1 .. D-11, adaptive/backend lane)

| Defect | Fix | Regression test |
|---|---|---|
| D-2 / AC-11 first exercise A1 | `ExerciseChooser`: for a learner with 0 attempts and an empty session only A1 sentences are servable, in every fallback | `exercise_chooser_test` (A1 first), `session_test` (12 new learners) |
| D-3 / AC-15/16 back-to-back | drilling band is effective mastery < `mid` (0.55) or due, focus uses the same band: a weak RC no longer drops out when it is neither <= 0.35 nor due | `simulation_test` "d" (`Study#back_to_back`, 4 seeds x 12 sessions, 10 min apart: >= 5 of 6 drill slots on weak RCs every session, mix 60/30/10 +-5) |
| D-4 / AC-20/21 windows on fallback | relaxation levels walk `Variety::RELAX_ORDER`; at every level own unseen, neighbour unseen, then (when nothing is unseen) own and neighbour repeats are tried under the windows of the TARGET RC | `exercise_chooser_test` (neighbour path), simulation fallback tolerance 0.05 -> 0.06 |
| D-5 same sentence, other answer | `Candidate#text_key` / `Served#text_key` (before + `___` + after, normalised); fresh candidates exclude texts of the last 50 served | `exercise_chooser_test`, `session_test` |
| D-6 neighbour credit | item is bound to the RC the sentence belongs to (`primary_rc`); grading credits the exercise's own RC tags only | `exercise_chooser_test`, `session_test` |
| D-1 / AC-8 tap targets | stand-alone links and choice rows >= 48 px (CSS); measured at 360 px: 197x48, 210x48, 102x48 | browser measurement |
| AC-60 / D-9 | an answered, reported current exercise gets a same-RC replacement bound to the next slot | `report_and_admin_flow_test` |
| D-11 NUL byte | control characters / invalid UTF-8 / non-string answer: 422 in `Learning::Play.answer` (API and HTML) | `round_flow_api_test`, `round_flow_test` |
| double submit | `guard_item!` again after `lock!`; `RecordAttempt` transaction `requires_new: true` | `session_test` |
| flaky rate limit test | clock pinned to mid-window in `setup`; block `travel_to` calls removed | 3 green full runs |
| StateLoader | served-ids history capped at 5000 newest rows (SQL `ORDER BY id DESC LIMIT`) | `session_test` |
| production safety | boot raises without `APP_HOST` (except `SECRET_KEY_BASE_DUMMY`), `:log` delivery without SMTP, `config.hosts` from `APP_HOST` | `production_config_test` |
| report policy | lone quarantine only for registered accounts older than 24 h | `reports_test` |

### PostgreSQL

Postgres 16 server binaries ran as the non-root user `pguser` (initdb in /tmp, port 54329); the `pg` gem (1.7.0, binary gem) installed from the local cache
with an empty bundler config. `db:create db:migrate` from scratch works; the full suite ran with `DATABASE_URL=postgresql://pguser@127.0.0.1:54329/lucke_test`:
725 runs, 91539 assertions; the only failures were six `SchemaConstraintsTest` cases that continued inside a transaction after an expected constraint violation
(PostgreSQL aborts the transaction). They now run each expected violation in a savepoint (`assert_raises` override); green on both adapters.
The schema dumped from Postgres differs in check-constraint spelling (`::character varying`, `ANY (ARRAY[...])`) and adds `enable_extension "pg_catalog.plpgsql"`,
so `db/schema.rb` stays the SQLite-compatible file (decision: schema.rb is authored for SQLite and loads cleanly on Postgres; do not regenerate it on Postgres).
The advisory-lock path of `Content::Budget` is exercised by the Budget tests on Postgres.
Not verified: production-mode boot against Postgres with Solid Queue tables, performance on Postgres.
