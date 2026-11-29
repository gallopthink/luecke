# QA report, round 2

Verdict: **NOT YET**. Master 49307ef. Suite green (744 runs, 91641 assertions, 0 failures, 0 skips) and 9 of the 16 round-1 defects are fixed. But AC-30 (MUST) still fails: 63% of A1 wrong-answer notes use words outside the A1 list (D-7, unchanged cause). AC-21 still fails on the noun window (D-4, reduced), and the mock pool is still visibly unnatural (D-12).

Date: 2026-10-18. No application code changed. Scripts: `script/qa/r2_screens.mjs`, `r2_probe.rb`, `r2_targets.mjs` (new), plus round-1 scripts. Screenshots: `docs/qa-screenshots/qa3/`. Scratch DBs seeded fresh (2735 active sentences, 153 RCs, 749 seeds, 0 failed), mock generator, no `ANTHROPIC_API_KEY` set anywhere.

## Round-1 defects

| ID | Round 1 | Status | Evidence |
|---|---|---|---|
| D-1 | minor tap targets | FIXED | Links 48 px high at 360 px; radio inputs are 24 px but their labels are 48 px (`r2_targets.mjs`). `e2e_pages` AC-8-targets still lists the 24 px inputs; effective target is the label. |
| D-2 | major AC-11 | FIXED | `first_exercise.rb`: 150 of 150 new learners get A1, tier 1. Chips never in answer order (0 of 450). |
| D-3 | major AC-15/16 | FIXED, supply caveat | Back-to-back W = 5,6,7,6,6,6,6,6 for 8 sessions (was 0 from session 3); mix 60/30/10. W then drops to 0 (back-to-back) or 1 (daily) from session 9 or 10 because W has only 51 active sentences. |
| D-4 | major AC-20/21 | STILL OPEN (reduced) | 200 pinned serves of ART.DAT.F.DEF: frame violations 31 (was 52), noun violations 36 (was 39). First 50 (AC-21 scenario): frame 0, noun 4 (was 7 and 3). Neighbour fallback still 170 of 200. |
| D-5 | major same text | FIXED | 2735 rows, 2735 distinct texts; 0 repeated texts in 200 serves. |
| D-6 | minor W credit | FIXED | `w_primary` equals `w_any` in all runs. |
| D-7 | major AC-30 | STILL OPEN | `notes_a1.rb`: 695 violating hits in 1108 notes (63%): "fehlt" 346, "anderen"/"Reihenfolge" 173 each. |
| D-8 | minor field names | STILL OPEN | Summary reads "1 Ding stimmt nicht. ist zu kurz (mindestens 10 Zeichen)". |
| D-9 | minor AC-60 | FIXED | API: wrong answer, then report: attempt kept (attempts_count 1), replacement item returned. |
| D-10 | minor ß | STILL OPEN (half) | "+2 Punkte" text fixed ("1 für die Antwort + 1 Bonus = +2 Punkte"). `die grossen Strassen` still shows only "Mit ß: großen", not Straßen. |
| D-11 | major NUL byte | FIXED | Production mode, API: NUL 422, control char 422, number/array 422, 5000 chars 422, lone surrogate 400. No 500. |
| D-12 | major unnatural mock | STILL OPEN (reduced) | 40-sentence sample: 11 clearly unnatural or illogical (28%), 6 more stilted. About 596 of 1986 mock sentences (30%) carry a bolted-on tail. |
| D-13 | minor misleading note | STILL OPEN | `dem neue Chef`: "„neue“ hat die Endung für ein Adjektiv ohne Artikel. Hier steht aber ein Artikel...". |
| D-14 | minor placement | FIXED for the B1 case | B1 learner public B1 at 20 (was A2). Fast learner all-correct reaches C1 at 20; slow stays A1. |
| D-15 | minor seeds rejected | FIXED | Seeding: 749 created, 0 failed. |
| D-16 | info param names | STILL OPEN | Contract still has `invite_code` (join) vs `code` (preview). |
| D-17 | info | STILL OPEN | HTML 429 is still `text/plain` (rack-attack responder). |

## Re-run results

| Area | Result | Evidence |
|---|---|---|
| Suite | PASS | 744 runs, 91641 assertions, 0 failures, 0 errors, 0 skips. |
| Guest flow, real Chromium, 360 and 1280 px | PASS | `e2e_guest`: 5 sessions of 10, zero-mistake recap, empty and whitespace input, axe serious/critical 0 on start, exercise, wrong feedback, recap, mastery, board, rules, groups; no horizontal scroll. Only console output: dev-mode "preloaded but not used" CSS warnings (see N-2). |
| Wrong answers show the right rule card | PASS | Dativ plural: "Der Dativ: Artikel" + "Pluralformen"; genitive: Genitiv note naming "aufgrund"; `denenx`: relativpronomen card. Real notes name the verb: `den Chef` after "Ich gebe ___ das Handy": "Bei „geben“ steht die Person im Dativ... „dem“ (maskulin)". |
| Umlaut and ß | PASS | `schoenen Maeusen` ok; `schonen Mausen`, `schonen Mäusen`, `schönen Mausen` rejected; mixed forms ok; `grossen Strassen` accepted (no bonus); `großen Straßen` gives 2 points; ae/oe/ue no bonus. |
| Signup and merge | PASS | Guest to registered in place, points and group membership kept; second guest logging in: merge screen "15 + 15 = 30", total 30 after confirm; replay idempotent (`e2e_accounts`). |
| Leaderboards | PASS | Weekly and all-time, own rank shown, topic board, ties. See N-1. |
| Groups | PASS | Create, code, invite link (no member names leaked), unnamed guest gets name step first, join, board, leave (membership 0), kick, rotate, expired code, non-member 404. |
| Report modal | PASS | 4 categories, category required (German error), 500 char limit, queue row, replacement item served, axe clean. |
| Mastery page | PASS with N-3 | Renders, axe clean; 3377 px tall at 360. |
| Account deletion | PASS | Wrong password refused; correct password: identity and user rows gone, old session 401, login fails, absent from board. |
| Mock variety, 200 serves of one RC | Improved | 200 distinct texts, 87 frames, 101 nouns, work share 48%, 0 sentence repeats (round 1: 192 / 78 / 100 / 49%). Frame max 7 uses (was 12). |
| Number-forced gaps (AC-71) | PASS (suite) | `ContentNumberReadingTest`, `NumberReadingTest` in the green suite. In the 40-sentence sample every number reading is forced. |
| No API key | PASS | Dev and production servers served rounds with no key. Latency, production mode: start p50 31 ms, answer p95 36 ms, next item p95 45 ms (small sample). |
| Production boot | PASS | No `APP_HOST`: boot raises with a clear message. `SECRET_KEY_BASE_DUMMY=1`: exempt. Full env: `config.hosts` set, `force_ssl` true, HSTS 63072000, bad Host 403, session cookie secure, CSP nonce. |
| Keyboard, German-only, zoom, PWA, legal, iOS | PASS | `e2e_pages`: AC-7 keyboard trace now works (input to "Weiter" each round), AC-27, 57, 65 static, 67, 69, 73; axe 0 on 42 page-states. |

## Naturalness sample (40 mock sentences, seed 7)

Clearly unnatural or illogical (11): "Bei keinem konkreten Fehler, der sehr wichtig ist, hilft uns die IT."; "Zwecks guten Datenschutzes, der sehr nützlich ist, trifft sich das Team am Montag."; "Für uns alle reicht billiges Gemüse nicht."; "Im Flur begegnen wir meinem freundlichen Kind, das heute Zeit hat, jeden Morgen."; "Das Geschäft, dem die Kunden vertrauen, ist schon lange im Geschäft."; "Im Alltag kostet billiger Käse viel Geld."; "Mit der neuen Anlage spart die Firma frischen Strom, der sehr schön ist."; "Im Mai stellen wir Kollegen ein, denn sie sind neu hier."; "Wir gewinnen Wärme aus ruhiger Sonne, die sehr schön ist."; "Die Firma bestellt ein kurzes Regal noch heute, denn es ist neu hier."; "Ich lege ihn auf eine alte Tasche, denn sie ist nicht teuer."
Stilted (6): Mitglied/Expertin sentences with "das sehr nett ist", "An der Schulung nehmen keine Freundinnen teil.", "Auf die Anfrage antwortet jede lustige Chefin sofort.", "Paul ist neu im Team. Die Nachbarin holt ihn vom Bahnhof ab."
Ungrammatical 0; wrong answer key 0.

## New defects

| ID | Sev | Description |
|---|---|---|
| N-1 | minor | Leaderboard list is cached 30 s; right after naming, the first named user saw "Noch niemand hier" despite 36 points (`e2e_social` AC-47-board and AC-50-ui FAIL, passes after 30 s). The empty state hides the own `me` row. |
| N-2 | minor | Dev mode: browser console warnings "preloaded using link preload but not used" for tokens, components, application CSS on exercise pages. Production not checked in a browser. |
| N-3 | minor | `/staerken` is 3377 px tall at 360 px and lists unpractised RCs as "Schwächen üben ... Neu, 0 von 4" for a learner with 15 points. |
| N-4 | minor | 41 RCs have under 20 active sentences (round 1: 34); minimum 2 (ADJ.NOM.N.WEAK, ADJ.NOM.PL.STRONG). Supply per weak RC lasts about 9 sessions; the fix is a Claude top-up, which is not testable here. |

## Not executed

Lighthouse, real iOS, live Claude generation and budget (AC-25/26), Postgres (SQLite only here; production server run used SQLite via `DATABASE_URL`), HTML NUL-byte POST in a browser (covered by `round_flow_test`).
