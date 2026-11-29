# Product brief: Lücke (German grammar trainer)

Source of truth for decisions: `docs/00-brief.md` (final, not reopened here). Assumptions are labelled **[A-n]** and listed in `docs/00-assumptions.md`.

## 1. Problem
Learners of German at A1-C1 know the case/gender/ending tables in theory but fail to produce the right form under time pressure, especially article + adjective + noun combinations (e.g. `dem kleinen Mann`). Existing tools either (a) teach grammar only implicitly and explain it poorly, (b) drill vocabulary rather than inflection, or (c) re-serve the same sentences until the learner memorises the sentence instead of the rule. Evidence below; the underlying learner pain is partly an **assumption [A-1]** (no primary user research done).

## 2. Personas
1. **Mara, 29, B1 learner (Spanish speaker living in Germany).** Job: "Stop making Dativ/Adjektivendung mistakes in emails and at work without sitting through a textbook." Needs fast daily 5-minute practice that finds her weak spots. Reads simple German fine, so German-only feedback is acceptable.
2. **Tom, 17, A1/A2 beginner (school or integration course).** Job: "Learn der/die/das and the cases in a way that does not feel like a test." Needs very simple German in explanations and zero sign-up friction (start as guest).
3. **Jonas, 41, C1 exam candidate.** Job: "Close the last gaps: Genitiv, n-Deklination, relative pronouns, mixed declension." Needs hard, varied content and a way to compare with a study group (friends board).

## 3. Competitive landscape
| Product | What it is (official source) | Price | Strength (stated by vendor) | Gap relative to our job |
|---|---|---|---|---|
| Clozemaster | Fill-in-the-blank exercises: sentence with one word removed, pick from choices or type; spaced repetition. [clozemaster.com](https://clozemaster.com/), [clozemaster.com/pro](https://clozemaster.com/pro) | Core free; Pro monthly/yearly, amounts n/a, not verified | Mass exposure to sentences in context; Pro adds unlimited sentences, stats, custom intervals | Blanks one word, not a whole inflected phrase from base forms. Whether it models grammar at rule level is n/a, not verified |
| Duolingo | Free gamified course on web and app. [duolingo.com German course](https://www.duolingo.com/course/de/en/Learn-German) states "100% free" | Free tier stated; paid plans n/a, not verified | Bite-size lessons, habit loop | n/a, not verified. We make no claim about its grammar teaching |
| Lingvist | Adaptive spaced-repetition course; level assessment; grammar tips on case and declension beside exercises. [lingvist.com/course/learn-german-online](https://lingvist.com/course/learn-german-online) | Free trial; price n/a, not verified | Automatic level assessment, spaced repetition | Grammar appears as tips; page lists no rule-level syllabus (absence on one page, not proof of absence) |
| Babbel | Structured paid course A1 upwards. Official price page requires JavaScript and could not be read ([my.babbel.com/en/prices](https://my.babbel.com/en/prices)) | n/a, not verified officially. A third-party review reports $8.95-17.99/month (US) [alllanguageresources.com](https://www.alllanguageresources.com/babbel-german-review/); secondary source, may be outdated | Course structure, adaptive recommendations (per review) | Paid per that review. Review also says review exercises do not reinforce grammar concepts and that it is less suited to advanced learners (secondary source) |
| Smarter German adjective trainer | Free browser trainer: 30 exercises, choose a case, fill in adjective endings, instant feedback, no account. [smartergerman.com/adjective-training](https://smartergerman.com/adjective-training/) | Free | Zero friction, focused on one topic | One topic, fixed 30 items, no stated adaptivity or progress tracking |
| Anki (+ community decks) | Flashcard program with scheduling by self-rated recall, free sync via AnkiWeb. [apps.ankiweb.net](https://apps.ankiweb.net/) | Desktop and Android free; iOS price n/a, not verified (page implies paid) | Flexible, powerful scheduling | Decks are user-made fixed cards; no rule-context model out of the box; setup effort (our inference, not a vendor claim) |
| DW Nicos Weg / learngerman.dw.com | Free video course from Deutsche Welle | n/a, not verified (site blocked from fetch) | n/a, not verified | n/a, not verified. Excluded from differentiator reasoning |

Evidence limits: no first-hand testing of any product; the "gap" column mixes vendor pages and my inference and is labelled accordingly. Third-party reviews and a 2014 blog post that were used in the first draft were removed or demoted.

## 4. Differentiator
1. **Whole-phrase production from base forms**: chips show `klein, Mann, der`; learner types `dem kleinen Mann`. Cannot be solved by guessing one word.
2. **Rule-context mastery model** (e.g. Dativ + feminin + bestimmter Artikel) driving what is served next. Of the products checked, vendor pages describe scheduling of sentences/cards/words or lessons; none was verified to model rule-contexts (limited evidence).
3. **Never the same content twice** via an LLM-generated, deterministically verified, tagged pool with recently-seen memory and diversity constraints.
4. **German-only feedback that names the exact rule** with reviewed rule cards plus a sentence-specific note.
5. Free, guest-first, no streak pressure.

## 5. MVP scope
| # | Feature | Priority |
|---|---|---|
| F1 | Gap exercise with chips, typed full-phrase input, deterministic checking (typo tolerance, umlaut alternatives, multiple valid answers) | MUST |
| F2 | Adaptive rule-context mastery, exercise selection (drill / frontier / review), in-flow placement, and the tagged sentence pool behind it (seed bank, mock generator, validation pipeline, background top-up, LLM budget cap, variety guarantees) | MUST |
| F3 | German-only feedback: rule cards + sentence-specific note, accessible and announced | MUST |
| F4 | ~10-exercise sessions with recap, "weiter üben" | MUST |
| F5 | Identity and platform: guest-first, optional email+password sign-up with progress merge, bearer + cookie auth, versioned OpenAPI `/api/v1`, installable PWA (manifest + service worker) | MUST |
| F6 | Leaderboards: global, per-topic, friends/invite groups; weekly + all-time; points weighted by rule difficulty | MUST |
| F7 | "Fehler melden" error reporting pulling the sentence from the pool into a review queue | MUST |
| S1 | Offline-shell depth for the PWA (cached app shell and last session usable offline) | SHOULD |
| S2 | Admin review queue UI for reported sentences (a list/approve/reject endpoint is enough for MUST) | SHOULD |
| S3 | Progress overview page (mastery per topic) | SHOULD |
| S4 | Password reset by email | SHOULD |
| L1 | Native apps, audio, verbs/word order, billing, teacher features, other UI languages | LATER / out of scope |

MUST count is 7. The pool and generation pipeline is part of F2 and is tested by AC-22 to AC-26.

**Cut order if time runs out** (cut first to last; each step keeps the core loop F1-F4 and the global board):
1. Friends/invite groups (AC-53 to AC-55)
2. Per-topic boards (AC-52)
3. Weekly view of boards (AC-51), keep all-time
4. S1 to S4 as listed
5. Background top-up and LLM generation (ship seed bank + mock generator; AC-26 becomes N/A)
Never cut: F1, F2 selection and variety, F3, F4, F5 guest identity, F7, global board. If those cannot ship, the product is not releasable.

## 6. Acceptance criteria
Conventions: "pool" = tagged sentence pool; "rule-context" (RC) = fine-grained tag such as `dat.fem.def`; "session" = one run of ~10 exercises (default exactly 10). Seeded-state tests use the test-only fixtures/mocks (offline mock generator, seed bank). Thresholds referenced as **[A-n]** are assumptions that QA should treat as the spec until changed.

### F1 Gap exercise with chips
- **AC-1** Given an exercise is shown, When the page renders, Then it shows exactly one sentence containing one gap marker, a set of chips in base form, one text input and one submit button; the chips are not in the order of the correct answer in at least 95% of 200 served exercises (scramble check; chips of length 1 excepted).
- **AC-2** Given the exercise `Ich gebe ___ ein Buch.` with chips `klein, Mann, der`, When the learner types `dem kleinen Mann` and presses Enter, Then the answer is marked correct and no rule card is shown.
- **AC-3** Given the same exercise, When the learner types `dem kleine Mann` (wrong ending), Then it is marked incorrect even though the edit distance is 1.
- **AC-4** Given the exercise `Ich besuche ___ .` with chips `Freundin, mein`, expected answer `meine Freundin`, When the learner types `meine Freundinn` (5+ character token, one-letter typo, typed token is not a valid German word), Then it is accepted as correct with a hint showing the correct spelling; and When the learner types `meine Freundin` with `meinen` instead of `meine`, Then it is rejected (ending errors are never forgiven). [Rule per A-3.]
- **AC-5** Transliterations are accepted, slips are rejected. Given an expected answer containing `ä`, `ö`, `ü` or `ß` (e.g. `schönen Mäusen`), When the learner types the transliteration `ae`/`oe`/`ue`/`ss` for the umlaut or ß (e.g. `schoenen Maeusen`), Then it is accepted; and When the learner types a form where an umlaut is dropped, added or swapped (e.g. `schonen Mausen`, `schonen Mäusen`, `schönen Mausen`), Then it is rejected, and typo tolerance (AC-4) never forgives such a slip (a to ä). `ss` for `ß` is accepted too, with the ß bonus rule in AC-75.
- **AC-6** Given an exercise whose answer key lists more than one valid variant (e.g. Genitiv `des Mannes` and `des Manns`, or Dativ `dem Hund` and `dem Hunde`), When the learner enters any listed variant, Then it is accepted; and Given a form not in the list (e.g. `den Hund` for the Dativ gap), Then it is rejected.
- **AC-7** Given the learner has typed an answer, When they press Enter, Then the answer is submitted; When feedback is shown and they press Enter or Tab-then-Enter on "Weiter", Then the next exercise loads without using the mouse.
- **AC-8** Given a viewport of 360x640 px, When any exercise or feedback screen renders, Then there is no horizontal scrolling and all interactive elements are reachable and at least 44x44 px.
- **AC-9** Given empty or whitespace-only input, When submit is pressed, Then nothing is graded, no attempt is recorded and the input shows a German prompt to enter an answer.
- **AC-10** Given the answer key stored with a pool sentence, When the sentence is served, Then the key equals the output of the deterministic inflection engine for the sentence's lemmas + features (verified by a test that recomputes all pool/seed items; zero mismatches).

### F2 Adaptive rule-context mastery, selection, variety
- **AC-11** Given a new learner (no history), When their first exercise is requested, Then it has CEFR level A1.
- **AC-12** Given a learner answering correctly, When 20 exercises have been completed, Then the system reports a placement level (A1-C1) on the progress endpoint and has served at least 3 distinct rules/topics from at least 2 CEFR levels (ramp is quick) **[A-4]**; no separate test screen exists.
- **AC-13** Given an attempt is recorded, When the answer is correct, Then the mastery estimate of the exercise's RC increases; When incorrect, Then it decreases; both without altering the mastery of RCs not tagged on the exercise (tags come from the generation spec).
- **AC-14** Given a RC with mastery m last practised at time t, When the clock is advanced 30 days with no practice (test clock), Then the stored/derived mastery is strictly lower than m (time decay), and the RC becomes "due" according to the spaced-repetition schedule.
- **AC-15 (weakness targeting)** Given a seeded learner where RC `W` has mastery <= 0.35 and at least 5 other eligible RCs have mastery >= 0.75, and enough unseen pool sentences exist for `W`, When a 10-exercise session is generated, Then at least 5 of the 10 exercises are tagged `W` (or, if several RCs are weak, at least 5 are tagged with the weak set, with the weakest receiving the most).
- **AC-16 (mix)** Given the same learner, When 20 sessions are simulated with the mock generator, Then on average per session: drill 50-65%, new frontier 20-35%, review of mastered 5-15% of exercises **[A-5]**, and at least 1 frontier and at most 2 review items appear in every session where frontier RCs exist.
- **AC-17 (re-targeting)** Given the learner answers `W` correctly 4 times in a row across a session, When the next session is generated, Then the share of `W` exercises is lower than in the previous session, and when mastery of `W` reaches >= 0.75 it is classified as review, not drill.
- **AC-18 (difficulty rises)** Difficulty tier is an integer 1-5 stored on every sentence: tier = clamp(1 + chipsBeyond2 + distractorFlag + frameBand, 1, 5), where chipsBeyond2 = max(0, chip count - 2) capped at 2; distractorFlag = 1 if the spec marks a gender/case-ambiguous trap (e.g. identical forms across cases, n-Deklination noun), else 0; frameBand = 0 for frame CEFR A1-A2, 1 for B1-B2, 2 for C1 (the final value is capped by the clamp). Given an RC with mastery >= 0.8 over its last 5 attempts, When the next exercises for that RC are selected, Then each has tier >= the previous tier and tier strictly increases at least once in 5 selections until tier 5 is reached. Given mastery <= 0.35, Then the tier does not increase.
- **AC-19 (no repeat of sentences)** Given any single learner, When 100 exercises are served, Then no sentence ID appears twice within the learner's last 50 served exercises, and no sentence ID is served again at all while unseen sentences for the required RC remain in the pool **[A-6: N=50]**.
- **AC-20 (frame/lemma diversity in a drill)** Given a session with k >= 4 exercises of the same RC, When they are served, Then (a) all k have distinct sentence frame IDs, (b) no gap head lemma (the noun) repeats within any window of 5 consecutive exercises of that RC, (c) at least min(k, 3) distinct topics (e.g. food, work, travel) appear, and (d) at least 2 distinct registers (e.g. informal/neutral/formal) appear when k >= 6.
- **AC-21 (across sessions)** Given 5 consecutive sessions all heavily drilling the same RC, When the served exercises are compared, Then no frame ID repeats within the last W exercises of that RC, where W = min(15, F - 1) and F is the number of frames available at the learner's level for that RC (so W shrinks when frames are scarce), and no noun lemma repeats within the last 10 exercises of that RC **[A-6]**.
- **AC-22 (near-duplicates)** Given a candidate generated sentence whose normalised similarity to an existing pool sentence of the same RC is above the configured threshold (default Jaccard on tokens >= 0.8 **[A-7]**) , When it is processed by the pipeline, Then it is rejected and not added to the pool.
- **AC-23 (supply fallback)** Given fewer than 20 unseen pool sentences remain for RC `W` for a learner, When a session is generated, Then the session is still complete with 10 exercises (using neighbour RCs or the least-recently seen sentences, never an immediate repeat of one from the last 10) and a top-up job for `W` is enqueued.
- **AC-24 (pool only)** Given no `ANTHROPIC_API_KEY` is set, When the app starts and a learner starts a session, Then the session is served from the seed bank/mock generator with no external network call and the request completes in < 300 ms server time at p95 on the test machine **[A-8]**.
- **AC-25 (validation gate)** Given a generated sentence, When any one check fails (deterministic inflection mismatch, second-LLM-pass disagreement, dedup, ambiguity check), Then it is not added to the pool and the failure reason is logged.
- **AC-26 (budget cap)** Given the default daily generation budget of USD 0.50 (configurable, hard cap) with per-model price pairs and the generator model defaulting to `claude-sonnet-5-5` (verifier model configurable by env, defaulting to the generator model if unset), When the cost recorded or reserved for the day (generator, verifier and any feedback-polish call) reaches the cap, Then no further LLM call is made until the next day, a failed or timed-out call keeps its reservation, and learner sessions are unaffected (served from seed bank/pool).

### F3 German-only feedback with rule cards
- **AC-27** Given any screen of the app, When it is rendered, Then all UI text, rule explanations and feedback are in German, with no English strings visible (automated scan of rendered strings against an allowlist for proper names/code; error report of API field names excluded).
- **AC-28** Given an incorrect answer, When feedback is displayed, Then it shows (a) the learner's answer, (b) the expected answer, (c) a sentence-specific note that names the offending word, the trigger (case and the preposition/verb or function causing it) and the gender/number, and (d) a link/expand control to the reviewed rule card for each RC tagged on the exercise.
- **AC-29** Given the exercise `Ich gebe ___ ein Buch.` and the wrong answer `den kleinen Mann`, When feedback is shown, Then the note mentions Dativ, the word `geben`/indirect object trigger and masculine; and the rule card is the one tagged to the exercise's RC.
- **AC-30** Given an A1 learner and a C1 learner see feedback for different RCs, When rendered, Then A1 notes use only vocabulary from an A1 allowed-word list plus the grammar terms from a fixed glossary (checked by a script, 0 violations). The A1 allowed-word list and the grammar glossary are deliverables owned by the grammar-linguist agent and must exist as versioned files before F3 is accepted **[A-9]**, and no sentence exceeds 15 words at A1.
- **AC-31** Given the LLM note generator fails or times out (simulated), When feedback is requested, Then a template-generated note is shown within 500 ms and feedback is not blocked.
- **AC-32** Given every RC in the taxonomy, When the rule card repository is checked, Then each RC has a card with a title, a rule statement, a table or at least 2 examples, a `reviewed` flag, and the card is reachable by URL; cards ship with `reviewed: false` at launch, and the unreviewed status is visible to admins in the admin area. Native-speaker review of cards is a post-launch task, not a release gate.
- **AC-33** Given a correct answer, When feedback is shown, Then it is a brief confirmation (no rule card forced), with an optional "Regel ansehen" link.

### F4 Sessions and recap
- **AC-34** Given a learner starts a session, When they answer exercises, Then the session contains exactly 10 exercises and a progress indicator shows n/10.
- **AC-35** Given the 10th exercise is answered, When feedback is dismissed, Then a recap screen shows: number correct out of 10, points earned, the list of mistakes (learner answer vs expected), the rule card(s) for each distinct RC missed, and a "weiter üben" button.
- **AC-36** Given the recap is displayed, When "weiter üben" is pressed, Then a new session of 10 exercises starts, with no limit on the number of consecutive sessions (test: 5 in a row succeed).
- **AC-37** Given a started round was abandoned after 6 answers (tab closed), When the learner returns within 7 days, Then the 6 attempts are retained in mastery and points, and the learner is offered to resume the round or start a new one; no attempt is counted twice. After 7 days the round is no longer resumable but its recorded attempts remain.
- **AC-38** Given a session with zero mistakes, When the recap renders, Then no mistake section is shown and a positive German message appears.

### F5 Guest-first identity and accounts
- **AC-39** Given a first-time visitor with no cookie, When they open the app, Then the page loads with no login/sign-up wall and `GET /` creates no guest identity and sets no guest cookie; When they press "Üben" (the first `POST /runden`, one click), Then the guest identity is created, its cookie (HttpOnly, SameSite=Lax, Secure in prod) is set in that response, and attempts are stored server-side against it.
- **AC-40** Given a guest has completed 2 sessions, When the browser is closed and reopened (cookie kept), Then mastery and points are unchanged.
- **AC-41** Given a guest with progress P, When they sign up with a valid email + password (>= 10 chars **[A-10]**), Then an account is created, the guest's attempts, mastery states and points are merged into the account (totals equal to P), the guest identity is retired, and the learner remains logged in.
- **AC-42** Given an account already has progress A and a different guest with progress G signs in to that account, When the merge happens, Then the account has all attempts of both, points = A + G, and for each RC the mastery reflects the union of attempts (not the lower/higher of the two snapshots); the merge is idempotent (repeating it does not double count).
- **AC-43** Given an email that is already registered, When sign-up is attempted, Then the response is a generic validation error that does not reveal more than necessary and no second account is created; passwords are stored hashed (no plaintext in DB).
- **AC-44** Given valid credentials, When the client calls the API with `Authorization: Bearer <token>` instead of a cookie, Then the same endpoints work and return the same data; Given an invalid or expired token, Then HTTP 401 with a JSON error body.
- **AC-45 (parity)** Given the capability list (answer, sessions, recap, feedback, boards, groups, reports, account), When the app is inspected, Then every capability exists both as an HTML route and as a versioned `/api/v1` endpoint backed by the same services, the OpenAPI document is served and lists every `/api/v1` endpoint, and an automated parity test fails if a capability exists on only one side.
- **AC-46** Given any user, guest or registered, who has not chosen a display name, When leaderboards are loaded, Then that user does not appear on any board [A-11: display name required for everyone; the prompt "Name wählen" appears on the leaderboard page and before creating a group].
- **AC-47** Given a user sets a display name (2-20 chars, unique, not on the blocklist `data/grammar/blocklist_de.txt`; UI discourages real names), When boards are loaded, Then the user appears with that name and the same points; Given a blocklisted name, Then it is rejected with a German message.

### F6 Leaderboards
- **AC-48** Given points rules, When a correct answer is recorded for an exercise with rule difficulty d, Then points awarded = f(d) with f strictly increasing in d (e.g. A1 rule = 1 pt, C1 rule = 3 pts **[A-12]**); an incorrect answer awards 0 and never subtracts.
- **AC-49** Given the same sentence/exercise is submitted twice (replay or double click with the same attempt ID), When recorded, Then points are awarded once.
- **AC-50** Given the global board, When opened, Then it lists up to the top 50 by points with rank, display name and points, plus the current user's own rank even if outside the top 50, and offers a toggle between "Diese Woche" and "Gesamt".
- **AC-51** Given the weekly view, When a new ISO week begins (test clock, Europe/Berlin), Then weekly totals reset to 0 for all users and all-time totals are unchanged.
- **AC-52** Given a topic board (e.g. Dativ, Adjektivendungen), When it is loaded, Then it counts only points earned on exercises tagged with that topic, and a user with 0 points on that topic does not appear.
- **AC-53** Given a signed-in or named user creates a friends group, When created, Then an invite code and an invite link are generated; Given another user opens the link or enters the code, Then they join and see the group board; Given an invalid code, Then a German error message appears and nothing changes.
- **AC-54** Given a friends group board, When loaded by a non-member (by guessing the ID), Then the API returns 403/404 and no member data is leaked.
- **AC-55** Given a user is a member of a group, When they choose to leave, Then they vanish from that board and the points remain on global/topic boards.
- **AC-56** Given ties in points, When boards are rendered, Then ties share a rank (competition ranking) and are ordered deterministically by earlier achievement time.
- **AC-57** Given no streak mechanics are specified, When the app is used on consecutive/missed days, Then no streak counter, streak loss message or daily-reminder pressure UI is present.

### F7 Error reporting
- **AC-58** Given any exercise or its feedback screen, When it is displayed, Then a "Fehler melden" button is visible and reachable by keyboard.
- **AC-59** Given the learner presses "Fehler melden", When they submit (optional free-text note up to 500 chars and a category: Antwort falsch / Satz unnatürlich / Mehrdeutig / Sonstiges), Then the sentence is hidden from that reporter immediately and never served to them again, a review-queue entry is created (sentence ID, tags, expected answer, reporter ID, category, note, timestamp), and a German confirmation is shown. Given the sentence has reports from 2 distinct users, or 1 report from a registered (non-guest) user, Then it is quarantined for all learners within 1 second and is no longer served to anyone.
- **AC-60** Given a reported sentence is the learner's current exercise and an attempt was made, When the report is submitted, Then the attempt still counts for mastery and points exactly as without reporting (reporting never erases a miss; it only excludes future serving), and the learner receives a replacement exercise of the same RC.
- **AC-61** Given the same user reports the same sentence twice, When recorded, Then only one queue entry exists and it counts as one report; Given a user has made 20 report-based exclusions in one day (configurable cap), Then further reports are still stored in the queue but no longer hide additional items for that user that day and the user sees a German notice; Given more than 20 report submissions per hour from one user, Then HTTP 429.
- **AC-62** Given a quarantined sentence is approved by an admin (via the admin queue or endpoint), When re-activated, Then it can be served again to everyone except users who reported it; Given it is rejected, Then it is permanently removed from serving.

### Additional criteria (added after critic gate; IDs appended to keep earlier IDs stable)
- **AC-63** Given the exercise `Ich gebe ___ ein Buch.` with expected `dem kleinen Mann`, When the learner types `dem kleinen Man`, Then it is rejected as incorrect, because `Man` is below the 5-character threshold and is itself a valid German word (indefinite pronoun `man`, case-insensitive).
- **AC-64** Given any typed token that appears in the known-form index (lexicon of all pool/seed lemmas and their inflected forms plus a function-word list; an optional Hunspell-derived list may be added later), When the answer is graded, Then the token is never forgiven by typo tolerance, whatever its edit distance to the expected token; test with at least these pairs: `Man`/`Mann`, `Hund`/`Hunde`, `den`/`dem`, `kleine`/`kleinen`. Limitation, stated and accepted: a typo that produces a real German word outside the index can be forgiven; the app does not claim full German coverage [A-3].
- **AC-65 (installable PWA)** Given a production build served over HTTPS, When Lighthouse (or an equivalent installability check) is run, Then the app has a valid web app manifest (name, short_name, start_url, display `standalone`, icons 192 and 512 px incl. maskable), a registered service worker, and passes the installability check with no installability errors; and Given Chrome on Android, Then an install prompt or the browser's install option is available. (Offline depth is S1 and not tested here.)
- **AC-66 (accessibility)** Given every screen (exercise, feedback, recap, rule card, leaderboards, group join, sign-up, login, report dialog) at 360 px and 1280 px width, When axe-core and Lighthouse accessibility audits run, Then there are 0 violations of serious or critical impact; the feedback region has `aria-live="polite"` (or `role="status"`) so the result is announced without moving focus away from the Weiter control; and every function (answer, submit, continue, report, leaderboard tabs, join group, sign-up) is operable with the keyboard only, with a visible focus indicator, in logical tab order, and with no keyboard trap.
- **AC-67** Given the exercise screen, When it is zoomed to 200 percent text size, Then no content is clipped or overlapping (visual check at 360 px).
- **AC-68 (admin grant)** Given an account with no admin role, When it requests any admin page or endpoint, Then access is denied (403 for API, redirect/denied page for HTML); Given an operator runs `bin/rails admin:grant EMAIL=<email>`, Then that account gains admin access, and `bin/rails admin:revoke EMAIL=<email>` removes it; Given any configuration such as an `ADMIN_EMAILS` variable, Then it grants nothing (there is no auto-grant path).
- **AC-69 (legal pages and cookies)** Given any visitor, guest included, When they open `/impressum` and `/datenschutz`, Then both return 200 and are linked from the footer of every page, and each shows a clearly marked placeholder notice that the owner must replace before launch; Given the cookie inventory, Then only functional cookies are set (Rails session cookie, guest token cookie, pending-merge cookie; the theme preference is stored in localStorage only, not as a cookie), the privacy page lists exactly those, and no analytics or advertising cookie exists.
- **AC-70 (account deletion)** Given a signed-in user, When they send `DELETE /api/v1/me` (or use the HTML "Konto löschen" flow) with correct password re-authentication, Then the account, attempts, mastery states, memberships and display name are removed or irreversibly anonymised, all sessions and tokens are invalidated, leaderboard entries disappear, and a subsequent login with the old credentials fails; Given a wrong or missing password, Then nothing is deleted (401/403 with a German message).
- **AC-71 (number forced)** Given every seed and pool item, When the validator and the test suite run, Then each item's context forces exactly one grammatical number reading (agreeing verb, numeral, quantifier, antecedent or similar), chips carry no number cue, and the validator rejects any item with more than one number reading; a test over the full seed bank reports zero items with an ambiguous number reading.
- **AC-72 (group moderation)** Given a group owner, When they remove a member, Then the member vanishes from that group board and cannot rejoin with the old code after the owner rotates the invite code; Given an invite code older than 30 days that was not refreshed, Then joining with it fails with a German message; Given any user, Then they can report another user\'s display name, and an admin can rename or lock a name.
- **AC-73 (iOS install hint)** Given a registered user on iOS Safari, When they open the app, Then the "Zum Home-Bildschirm" install hint may be shown; Given a guest on iOS, Then the first hint is "Erst Fortschritt speichern" (sign-up prompt) and the install hint is not shown until they register.
- **AC-74 (group board periods)** Given a member joins a group, When the weekly board is shown, Then it counts the member\'s points of that week including points earned before joining, and the all-time board includes pre-join points.
- **AC-75 (ß bonus)** Given an exercise whose expected answer contains `ß` (e.g. `die großen Straßen`) and a base award of p points, When the learner types the correct `ß` form, Then the answer is correct and awards p + 1 points; When the learner types `ss` in place of `ß` (e.g. `die grossen Strassen`), Then the answer is also correct, counts fully for mastery exactly like the `ß` form, and awards the normal p points, and the feedback shows the `ß` spelling; Given `ae`/`oe`/`ue` transliterations, Then the award is p (no bonus, no reduction); Given an expected answer without `ß`, Then no bonus applies.

## 7. Non-goals (v1)
Billing; verbs/tenses; word-order exercises; prepositions as a drilled topic (only as case triggers); audio; native apps (API must allow them later); teacher/classroom tools; UI languages other than German; social features beyond boards; streaks; push notifications.

## 8. Success metrics
Targets are guesses **[A-14]** since there is no baseline.
- Activation: >= 60% of new visitors complete a first exercise; >= 40% finish the first session.
- Retention: >= 25% start a second session within 7 days.
- Learning proxy: for learners with >= 3 sessions on one RC, accuracy on that RC rises by >= 15 points between the first and last 10 attempts.
- Variety: repeat-sentence rate per user within 50 exercises = 0; learner-reported "gleicher Satz" complaints < 1% of sessions.
- Quality: reported-error rate < 1.5% of served exercises; confirmed-wrong rate after review < 0.3%.
- Conversion guest to account: >= 15% of users with 3+ sessions.
- Cost: LLM spend <= configured daily budget on 100% of days.
- Performance: next-exercise latency p95 < 300 ms.

## 9. Open questions (do not block build; defaults in assumptions)
1. Taxonomy granularity: how many RCs at launch (suggest 60-120)? Too many starves the data; the architect/content owner decides. Default: ~80.
2. Who reviews rule cards and flagged sentences (native-speaker reviewer needed)? Default: product owner.
3. Exact free-text tolerances and multi-answer policy for ambiguous gaps (see AC-4, AC-6).
4. Password reset (S5) email provider.
5. Verify DW Nicos Weg and Duolingo specifics with first-hand testing (research was limited by blocked/unfetchable pages).
