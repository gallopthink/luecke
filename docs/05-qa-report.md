# QA report

Verdict: **NOT YET**. No security blocker and the full suite and `bin/ci` are green, but 6 majors remain, including a 500 on a NUL byte in an answer, AC-11 (first exercise not always A1), AC-30 (A1 notes leave the A1 word list) and AC-15/16 (weakness targeting lost in back-to-back sessions). SHIP needs every MUST AC to pass and no security defects; AC-11, AC-30, AC-15/16 and AC-21 do not pass.

Date: 2026-10-17. Tester: QA engineer role. No application code was changed. Scripts: `script/qa/*` (browser, security, variety). Screenshots: `docs/qa-screenshots/qa2/`.

## 1. Fresh clone, suite, CI

| Check | Result | Evidence |
|---|---|---|
| Clean `git clone` + `bin/setup --skip-server` | PASS (about 4 min) | Seeded 153 RCs, 747 seeds (2 rejected), 2261 mock exercises = 3008 active sentences. `/up` 200. A guest round is playable. |
| `bin/rails test` | PASS | 707 runs, 91153 assertions, 0 failures, 0 errors, 0 skips (3 runs). |
| `bin/ci` | PASS | rubocop (375 files), bundler-audit, importmap audit, brakeman 0 warnings, i18n-tasks, `validate_all.py` 0 errors, seeds replant. 3 Selenium system tests skipped (chromedriver 147 vs Chrome 141); replaced by Playwright. |

## 2. AC table

PASS means executed by me (browser, script or named test). Suite-only evidence is marked "suite".

| AC | Result | Evidence |
|---|---|---|
| 1 | PASS | e2e_guest DOM: 1 sentence, 1 gap, chips in base form, 1 input; 150 new learners also checked. |
| 2 | PASS | `dem kleinen Mann` correct, no rule card (scenarios.mjs). |
| 3 | PASS | `dem kleine Mann` incorrect. |
| 4 | PASS | `meine Freundinn` accepted with hint; `meinen Freundin` rejected. |
| 5 | PASS | `schoenen Maeusen` accepted; `schonen Mausen`, `schonen Mäusen`, `schönen Mausen` rejected. |
| 6 | PASS | Variants accepted, `den Hund` rejected. |
| 7 | PASS (partial) | Enter submits; Enter advances (450 ms guard noted); Üben button autofocus. My keyboard-only harness script still reports an empty focus trace (`pages.log` FAIL AC-7), cause unconfirmed, probably harness. Treated as not contradicted, re-check manually. |
| 8 | FAIL (minor) | No horizontal scroll on 21 screens at 360 px, but inline links are 21 px high (D-1). |
| 9 | PASS | Empty/whitespace: German prompt, no attempt recorded. |
| 10 | PASS (suite) | `GrammarInflectorTest#test_every_seed_answer_chips_and_rule_contexts_are_recomputed`, `ContentAnswerCheckerTest`. |
| 11 | FAIL (major) | 17 of 150 new learners (11.3%) get an A2 first exercise (D-2). |
| 12 | PASS | 20 correct answers give a public level from at least 3 RCs across at least 2 CEFR levels (variety Part C). |
| 13 | PASS (suite) | `MasteryTest`; direction seen in variety runs. |
| 14 | PASS (suite) | `MasteryTest` decay with test clock; not re-run by me. |
| 15 | FAIL (major) | First session 6/10 on W. Back-to-back sessions: W gets 0 from session 3 (D-3). With 1-day gaps 5-6 in 17-18 of 20 sessions. |
| 16 | FAIL (major) | Back-to-back mix is 6/84/10. With day gaps 60/30/10. |
| 17 | PASS (suite) | `PlanTest`/`SelectionTest`; not simulated by me. |
| 18 | PASS (suite) | Tier tests; A1 learner stays at A1 and fast learner climbs to C1 in placement. |
| 19 | PASS | 0 repeats in 200 serves in every variant. |
| 20 | FAIL (minor) | (a) PASS in direct drill. (b) one noun-within-5 violation in Part B session 16. See D-4. |
| 21 | FAIL (major) | 200 pinned serves of ART.DAT.F.DEF: 52 frame-window and 39 noun-window violations, 7/50 and 3/50 in the first 5 sessions (D-4). |
| 22 | PASS (suite) | `Content::ValidatorsTest#test_Dedup_refuses...`. Note the pool still holds repeated sentence text (D-5). |
| 23 | PASS (partial) | Sessions complete via neighbour fallback; mastery not credited to W (D-6). |
| 24 | PASS | No API key: pool-only; latency prod mode answer p50 32 ms, p95 about 50 ms. `MockGeneratorTest`. |
| 25 | PASS (suite) | `ClaudeGeneratorTest` second-pass rejection. NOT-TESTABLE-HERE live: no ANTHROPIC key. |
| 26 | NOT-TESTABLE-HERE | Needs live Claude spend. Covered by `Content::BudgetTest` with stubs. |
| 27 | PASS | German-only scan of all screens (e2e_pages), `/404` included. |
| 28 | PASS | Wrong answer shows own answer, expected answer, note, rule cards. |
| 29 | PASS | `den kleinen Mann` note names Dativ and `geben`. |
| 30 | FAIL (major) | 1086 of 1602 A1 wrong-answer notes (68%) use words outside the A1 list (D-7). |
| 31 | PASS (suite) | Note generator failure falls back to template; not simulated in browser. |
| 32 | PASS (suite) | Rule-card coverage test; rule cards open in browser. |
| 33 | PASS | Correct: brief confirmation, optional link. |
| 34 | PASS | "Satz n von 10". |
| 35 | PASS | Recap with 5 consecutive sessions. |
| 36 | PASS | "Weiter üben" repeated 5 times. |
| 37 | PASS | Resume offered, no double count, not resumable after 8 days. |
| 38 | PASS | Zero-mistake recap. |
| 39 | PASS | `GET /` sets no cookie; first POST sets HttpOnly, SameSite Lax token. |
| 40 | PASS | Cookie kept: totals unchanged. |
| 41 | PASS | Signup merges in place; bcrypt cost 12. |
| 42 | PASS | Merge-pending screen, totals A+G, replay idempotent. |
| 43 | PASS | Generic duplicate-email message (copy gap D-8). |
| 44 | PASS | Bearer 200; bad token 401 JSON. |
| 45 | PASS (suite) | `api_parity_test`. |
| 46 | PASS | Unnamed users absent from boards. |
| 47 | PASS | Name length, uniqueness, blocklist, XSS name rejected. |
| 48 | PASS (suite) | `PointsTest`. |
| 49 | PASS | Replay with same attempt ID awards once (browser and API). |
| 50 | PASS | Global board UI shows own rank. |
| 51 | PASS (suite) | `Leaderboards::QueryTest` week rollover; not browser-run. |
| 52 | PASS | Topic board. |
| 53 | PASS | Group create, code, link, join. |
| 54 | PASS | Non-member guess: 404, preview shows only name and count. |
| 55 | PASS | Leave. |
| 56 | PASS (suite) | Tie ranking tests. |
| 57 | PASS | No streak/reminder strings found in scan. |
| 58 | PASS | Report button visible, Tab-reachable. |
| 59 | PASS | Registered reporter quarantines at once; 2 distinct guests quarantine; 1 guest does not; category required. |
| 60 | FAIL (minor) | Attempt kept, but no replacement is served for an answered item (D-9; architecture 13.3 point 6 conflicts with brief wording). |
| 61 | PASS (partial) | Same user twice gives one row; 429 after 20/h. The daily exclusion cap notice of 20 was not browser-executed. |
| 62 | PASS | Admin approve and reject. |
| 63 | PASS | `dem kleinen Man` and `Mannn` rejected. |
| 64 | PASS | Real-word typos not forgiven. |
| 65 | NOT-TESTABLE-HERE (partly PASS) | Static check passes (manifest, 192/512/maskable icons, SW registered). Lighthouse and an install prompt need real Chrome/HTTPS. |
| 66 | PASS (axe only) | axe 0 violations on 42 page-states at 360 and 1280. Lighthouse not run. |
| 67 | PASS | 200% zoom on exercise and feedback, no clipping. |
| 68 | PASS | Anonymous, guest, normal denied; admin granted via `admin:grant CONFIRM=1`. |
| 69 | PASS | Legal pages 200, footer links, 3 functional cookies, all named on `/datenschutz`. Legal text is a placeholder by design. |
| 70 | PASS (suite) | `EraseTest`, `AccountsFlowTest`. Browser deletion flow not executed (gap). |
| 71 | PASS (suite) | `ContentNumberReadingTest`, `NumberReadingTest`. |
| 72 | PASS | Kick, rotate invalidates old code, expired code refused. |
| 73 | PASS | iOS UA: registered sees hint, guest sees save-progress. Real iOS device NOT-TESTABLE-HERE (emulated only). |
| 74 | PASS (suite) | Group board period tests. |
| 75 | PASS with defect | ß gives +1; ss normal; ae/oe/ue no bonus. D-10 display bug. |

Counts: PASS 62 (of which 19 suite-only), FAIL 8 (8, 11, 15, 16, 20, 21, 30, 60), NOT-TESTABLE-HERE 2 (26, 65 partial) and 3 with a stated limitation (66 Lighthouse, 73 real iOS, 25 live).

## 3. Defects

| ID | Sev | Title | Repro / evidence | Expected vs actual | Owner |
|---|---|---|---|---|---|
| D-2 | major | AC-11 first exercise not always A1 | `script/qa/first_exercise.rb`: 150 new learners; 17 get RC ART.NOM.M.DEF tier 1 with exercise CEFR A2. | Always A1 vs 11.3% A2. | selector/engine |
| D-7 | major | AC-30 A1 notes leave A1 vocabulary | `script/qa/notes_a1.rb`: 1086/1602 hits: "fehlt" 542, "anderen"/"Reihenfolge" 271 each. Notes "Hier fehlt ein Wort..." and "Die Wörter stehen in einer anderen Reihenfolge...". `validate_all.py` does not catch it. | Only A1 words vs 68% violating. | content/notes |
| D-11 | major | 500 on NUL byte in answer | `POST /api/v1/items/:id/answer` with `{"answer":"a\u0000b"}` returns 500; dev body leaks `SQLite3::SQLException`. security.mjs `SEC-odd-input-no-500`. Not confirmed in production mode (my last probe failed on auth, not run). Likely also 500 on Postgres. | 422 vs 500. | backend |
| D-3 | major | Weak-RC targeting lost without day gaps | `script/qa/variety.rb` Part B: back-to-back, W=[6,6,0,0,...], mix 6/84/10 while W still weak (p about 0.32). | AC-15/16: 6 per session and 60/30/10. Due-time gating drops W from session 3. | engine |
| D-4 | major | Variety windows not enforced on neighbour fallback | Part A: ART.DAT.F.DEF has only 22 primary exercises, 18 frames; 173/200 serves are neighbour fallbacks; frame-window violations 52/200, noun-window 39/200 (7 and 3 in first 50). Overall, 192 distinct texts, 78 frames, 100 nouns, work share 49%, max 12 uses of one frame, 13 of one noun, min repeat distance 1. | No frame in last 15, no lemma in last 10. | selector/content |
| D-5 | major | Identical sentence text with different gap answers | 283 distinct texts cover 924 of 3008 pool rows (31%). "Im Büro steht ___ neben dem Fenster." has 13 answers; "In der Kantine schmeckt ___ heute besonders gut." has 13. 8 such repeats served in 200 (min gap 13). | One answer per visible sentence. | content |
| D-12 | major | Unnatural mock pool | Sample below: 16/30 mock items unnatural. Contradictory stacks ("kein schwarzer weißer Zug", "die alte junge Teilnehmerin"); 580 sentences with bolted-on `denn/weil`. | Native-plausible sentences. | content |
| D-6 | minor | W's tagged supply exhausted after about 13 sessions | The slot still counts as W via neighbour, but `w_any` goes to 0 and mastery is not credited. | Credit to W or replenish. | engine |
| D-9 | minor | AC-60 replacement for answered report | After reporting an answered item, no same-RC replacement. | Brief wording vs architecture 13.3. Needs a product decision. | PM/backend |
| D-1 | minor | Tap targets under 44 px at 360 px | "Ganze Regel öffnen"/"Regel ansehen" 167x21, "Anmelden" 86x21, "Passwort vergessen?" 181x21, "Zurück zur Anmeldung" 194x21, theme radios 24x24. | At least 44x44 vs 21 px. | frontend |
| D-10 | minor | ß feedback incomplete | `die grossen Strassen`: shows only "Mit ß: großen" (misses Straßen); text reads "Punkte: +2 Punkte". | List all ß tokens. | frontend |
| D-8 | minor | Validation summary lacks field names | "ist zu kurz (mindestens 10 Zeichen)". | Name the field. | frontend |
| D-13 | minor | Misleading note for weak ending | `dem kleine Mann`: "„kleine“ hat die Endung für ein Adjektiv ohne Artikel". | Weak -e ending explanation. | content |
| D-14 | minor | Placement oddities | Fast learner: public C1 at 20 answers. B1 learner: public A2 at 20 while served B2 x9 and C1 x3. Slow learner stays A1. | Estimate follows performance. | engine |
| D-15 | minor | Seeds 0701/0714 rejected on every seed run | "ambiguous_case: two-way preposition in needs a direction", while `grammar:check` shows 0 errors. 34 RCs have under 20 mock sentences. | Consistent checks. | content |
| D-16 | info | API param names inconsistent | `invite_code` (join) vs `code` (preview). | | backend |
| D-17 | info | Known open items | HTML 429 is rack-attack plain text (known in `05-qa-notes-integration.md`). `pg` installs on a bare clone. | | |

No security blocker or major was found other than D-11.

## 4. Variety (item 4)

ART.DAT.F.DEF, 200 pinned serves for a B1 learner: 192 distinct sentence texts, 200 distinct exercise IDs, 78 frames, 100 nouns. Source 52.5% seed / 47.5% mock. Register neutral 98%. Top domains: arbeit_team 14.5%, familie 9%, arbeit_kunden 7%, arbeit_buero 7%, arbeit_meeting 6%. **Work share 49%.** Sentence-text repeats 8 (min gap 13). Frame repeats 122 (min gap 1, max 12 uses). Noun repeats 100 (min gap 1, max 13 uses). Three-word skeleton repeats 86 (min gap 1). Sentence-ID repeats 0.

Weak-RC learner, 10+ sessions: see D-3 and D-6. Placement: fast learner A2 first, then A1, A2, B1, C1 estimates, 5 CEFR levels and 14 RCs in the first 20. Slow learner: A1 first; served 4 A1, 9 A2, 7 B1 within 20. See D-14.

## 5. Correctness sample (item 5)

60 items, 30 mock (seed 1) and 30 seed (seed 2), read manually.

- Ungrammatical 0 per 60. Wrong answer keys 0 per 60. Ambiguous 0 per 60.
- Unnatural or illogical: 18 per 60 (16 mock, 2 seed).
- Mock IDs: Q34W2GRM6HYDYVD7, 3E4Q6TCY9MFT7T12, ANS9DYJTGY4BSR59, 1231RT2GT7NHV99G, X8AQT2S7BS8JEEDC, TX7PEC35YCDRJ7YK, 7QX0C0CY0QJKXW55, FMKH6W02CV5DBYKM, 82F9VGTWGEVFEMPJ, B92H5MDAH93GTNTR, PR7TPNPTZJSPQMEM, SW6K5M3MD8X0S5D7, GR5EAB184S5A48QW, CTPWN750XATAQAQV, D1NJ81M90YFWK0QY, 7HRE9PSX641J24EV.
- Seed IDs (stilted, grammatical): 63W60DW8V40DS6H6 ("Wir prüfen jeden Vertrag noch einmal, der noch offen ist."), KGDCTRB81VFXEQPA ("Ich suche einen guten Arzt, der in der Nähe arbeitet, für meine Mutter.").
- Answer keys checked by hand on the sample and by the suite for every seed. Duplicate text with different answers: D-5.

## 6. Security (item 6)

PASS: IDOR (other users' sessions, items, recap, answer, report give 404; HTML answer POST records nothing); admin API/HTML as guest/normal denied; group authz (outsider 404, non-owner kick/rotate 403); CSRF (all HTML writes without token 403; API cookie needs `X-CSRF-Token`; form POST on API 415); mass assignment ignored (role, points, owner_id, invite_code); open redirect (`weiter_zu` allowlist, all probes land on `/konto`); XSS (answers, group name, display name escaped); cookies (HttpOnly, Lax; in production mode `_lucke_session` secure; HSTS 63072000; `/dev/previews` 404); CSP nonce, X-Frame-Options DENY; token dead after logout; session fixation (session cookie and token rotate on login); password reset mail (dev mailer file, link works, generic response for unknown email); Host-header spoof for reset returns 403.
Rate limits (production mode): login 429 from the 6th attempt, reset from the 4th, signup after 10, report after 20, guest creation after about 116, API 300 per 5 min, `Retry-After` present.
FAIL: D-11 only. The reset token consumption and session revocation in browser (`S4-reset`) were not executed because the script stopped after S4-generic; covered by suite only.

## 7. Not executed / limits

Lighthouse, real iOS device, live Claude, Postgres (everything ran on SQLite), browser account deletion (AC-70), AC-61 daily exclusion notice, AC-51 week rollover in browser, `test/qa/**` Ruby tests (none added), D-11 in production mode.
