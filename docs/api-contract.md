# API contract: Lücke (`/api/v1` JSON API and HTML/Turbo routes)

Status: v1 **revision 2** (design-gate decisions of `docs/08-design-gate-decisions.md` applied, 2026-10-16), architect. Companion files: `docs/openapi.yaml` (machine-readable, validated as OpenAPI 3.1; **the schema source of truth**), `docs/02-architecture.md` (why), `docs/data-formats.md`.
`docs/03-ux.md` (UX concept, written in parallel) has been reconciled: HTML routes follow its German route map, its screen data needs are covered by section 5 and its proposed endpoints are mapped to the final ones in section 6. Terminology: UX says "Runde", the API says `session` (brief wording); same thing.

Both the HTML controllers and the API controllers are thin adapters over the **same service objects** (`Learning::Session`, `Accounts::*`, `Leaderboards::*`, `Groups::*`, `Reports::*`). The tables in section 1 show the service call behind each endpoint and the HTML twin.

## 0. Conventions

| Topic | Rule |
|---|---|
| Base path | `/api/v1`. Breaking change = `/api/v2`; additive fields are allowed in v1 (clients must ignore unknown fields). |
| Format | JSON in and out (`Content-Type: application/json`), `snake_case`, UTF-8. Requests with another content type: 415 `unsupported_media_type`. Body > 16 KB: 413. |
| Ids | Opaque prefixed strings: `usr_`, `ses_`, `itm_`, `ex_`, `att_`, `grp_`, `rep_` + 16 random base32 chars. Never DB integers. |
| Time | ISO 8601 UTC with `Z` (`2026-10-15T18:04:11Z`). Weeks: `week_key` = ISO week of Europe/Berlin (`2026-W42`). |
| Language | `message`, notes, titles, rule cards: German. Codes and field names: English. |
| Auth | `Authorization: Bearer lk_<43 chars>` or the signed permanent cookie `lucke_token` (HttpOnly, SameSite=Lax, Secure in prod). Bearer wins if both are present. |
| CSRF | Not needed with Bearer. Cookie-authenticated `POST/PATCH/DELETE` must send `X-CSRF-Token` (value from `<meta name="csrf-token">`), otherwise 403 `csrf_failed`. |
| Idempotency | `POST /items/{id}/answer` via `client_attempt_id` (UUID). `POST /auth/guest` returns the current identity if authenticated. `POST /auth/merge` is idempotent. `POST /items/{id}/report` merges repeats. |
| Pagination | Cursor based on admin lists: `?cursor=<opaque>&limit=<1..100, default 25>`; response has `next_cursor` (null at the end). Boards use `limit` only (max 100). |
| Request id | Every response has `X-Request-Id`; errors repeat it in `error.request_id`. |
| Caching | API responses: `Cache-Control: no-store` except `/topics`, `/rule_cards*` (`public, max-age=300`, ETag) and `/openapi.yaml`. |
| Answer-key hygiene | `Exercise` payloads never contain answers, RC codes or case/gender hints; those appear in `Feedback` only after grading (or in `/admin/*`). |

### 0.1 Error envelope

```json
{ "error": { "code": "validation_failed", "message": "Bitte prüfe deine Eingaben.",
             "details": { "fields": { "email": ["ist ungültig oder bereits vergeben"] } },
             "request_id": "8c1f..." } }
```

### 0.2 Error codes

| HTTP | `code` | When | German `message` (example) |
|---|---|---|---|
| 400 | `bad_request` | Malformed JSON | „Die Anfrage war nicht lesbar.“ |
| 401 | `unauthenticated` | No credentials on an endpoint that needs them | „Bitte starte zuerst.“ |
| 401 | `invalid_token` | Unknown, revoked or expired token (also sets `WWW-Authenticate: Bearer error="invalid_token"`) (AC-44) | „Deine Sitzung ist abgelaufen.“ |
| 401 | `invalid_credentials` | Wrong email/password; same text for unknown email | „E-Mail oder Passwort stimmt nicht.“ |
| 403 | `forbidden` | Authenticated but not allowed (admin only, etc.) | „Dafür fehlt dir die Berechtigung.“ |
| 403 | `csrf_failed` | Cookie auth without valid CSRF header | „Sicherheitsprüfung fehlgeschlagen. Bitte lade die Seite neu.“ |
| 403 | `name_locked` | Name change by a user whose name an admin locked | „Dein Name wurde gesperrt.“ |
| 403 | `display_name_required` | Create/join group without display name | „Wähle zuerst einen Namen.“ |
| 404 | `not_found` | Unknown id, or not owned by the caller, or a group the caller is not in (no existence leak, AC-54) | „Nicht gefunden.“ |
| 404 | `invalid_invite_code` | Bad invite code (AC-53) | „Dieser Einladungscode ist ungültig.“ |
| 409 | `session_in_progress` | `POST /sessions` while one is open; `details.session_id` | „Du hast noch eine offene Runde.“ |
| 409 | `session_completed` | `next_item` after the 10th answer | „Diese Runde ist schon beendet.“ |
| 409 | `session_not_completed` | recap requested too early | „Die Runde läuft noch.“ |
| 409 | `already_answered` | Item answered with a different `client_attempt_id`; `details.feedback` has the stored feedback | „Diese Aufgabe hast du schon beantwortet.“ |
| 409 | `already_registered` | `/auth/signup` while logged in as registered | „Du bist schon angemeldet.“ |
| 409 | `already_member` | (join returns 200 instead; code reserved) | |
| 409 | `not_flagged` | approve/reject on an exercise that is not `flagged` | „Der Satz ist nicht gemeldet.“ |
| 413 | `payload_too_large` | | |
| 415 | `unsupported_media_type` | | |
| 422 | `validation_failed` | Field errors in `details.fields` (Rails error keys, German texts) | „Bitte prüfe deine Eingaben.“ |
| 422 | `empty_answer` | Blank answer; nothing recorded (AC-9) | „Bitte schreib eine Antwort.“ |
| 429 | `rate_limited` | Throttle hit; `Retry-After` header (seconds) and `details.retry_after` | „Zu viele Anfragen. Versuche es gleich noch einmal.“ |
| 500 | `internal_error` | Unhandled; logged with request id | „Etwas ist schiefgelaufen.“ |
| 503 | `pool_empty` | No servable exercise for any candidate RC (cannot happen with seeds loaded) | „Gerade gibt es keine Aufgabe. Bitte später noch einmal.“ |
| 503 | `service_unavailable` | `/health` degraded | |

### 0.3 Rate limits (rack-attack; counters in `Rails.cache`; keys use the bearer/cookie token digest if present, else the client IP)

| Limit | Key | Rule | Notes |
|---|---|---|---|
| General API | **valid** token digest, else client IP | 300 requests / 5 min | all `/api/v1`; unknown or invalid tokens use the IP bucket (no bucket minting). Client IP: `CLIENT_IP_HEADER` (Fly `Fly-Client-IP`; Render `X-Forwarded-For`, unverified) |
| Guest bootstrap | IP | **120 / hour** (`POST /auth/guest` and the implicit guest created by the first `POST /runden`), global ceiling is alert-only (no 429) | schools/NAT friendly; existing guests unaffected |
| Signup | IP | 10 / hour | |
| Login | IP+email: 5 / min, 20 / hour; IP alone: 30 / min | | never email alone (no lock-out DoS); generic 401 + 429 |
| Password reset | IP+email: 3 / hour; IP alone: 10 / hour | | the request always answers 202 (never reveals whether the email exists); reset link valid **1 hour** |
| Answer | user | 120 / min | |
| Report | user | **20 / hour** (A-13, AC-61); **20 report-based exclusions / day** (rev 2: further reports are stored with `counted: false` and neither hide nor quarantine) | merged repeats do not count |
| Create group | user | 10 / day | |
| Join group | user: 10 / 10 min; IP: 30 / 10 min | | invite-code guessing |
| Display-name change | user | 10 / day | |
| Admin | none beyond general | | |

Name reports (`POST /users/{id}/report`): 10 / day / user. Group tools (kick, rotate): 30 / hour / user.

Throttled response: `429`, `Retry-After`, error envelope. Test env: rack-attack on, with `Rack::Attack.cache.store = MemoryStore` and per-test reset.

---

## 1. Endpoint catalogue

Legend. Auth: **P** public, **U** any authenticated user (guest or registered; the web UI creates the guest cookie transparently), **R** registered only, **A** admin only. HTML twin = route in section 2.

| # | Method and path | Auth | Service call | HTML twin | Success | Errors |
|---|---|---|---|---|---|---|
| 1 | `GET /health` | P | `Health.check` | `/up` (Rails, plain 200) | 200 / 503 | |
| 2 | `GET /openapi.yaml` | P | static file `docs/openapi.yaml` | | 200 | |
| 3 | `POST /auth/guest` | P | `Accounts::GuestBootstrap` | implicit on first `GET /` | 201 / 200 | 429 |
| 4 | `POST /auth/signup` | P/U | `Accounts::Signup` (promotes guest) | `POST /registrieren` | 201 | 409, 422, 429 |
| 5 | `POST /auth/login` | P/U | `Accounts::Login` (+ `MergeGuest`) | `POST /anmelden` | 200 | 401, 422, 429 |
| 6 | `DELETE /auth/session` | U | `Accounts::Logout` | `DELETE /abmelden` | 204 | 401 |
| 7 | `POST /auth/merge` | R | `Accounts::MergeGuest` | `POST /konto/zusammenfuehren` | 200 | 401, 403, 422 |
| 8 | `POST /auth/password_reset` | P | `Accounts::PasswordReset.request` | `POST /passwort/vergessen` | 202 | 429 |
| 9 | `POST /auth/password_reset/confirm` | P | `Accounts::PasswordReset.confirm` | `PATCH /passwort/zuruecksetzen` | 204 | 422 |
| 10 | `GET /me` | U | | `GET /konto` | 200 | 401 |
| 11 | `PATCH /me` | U | `Accounts::DisplayName.set` | `PATCH /konto/name` | 200 | 422 |
| 12 | `DELETE /me` | U, re-authenticated (registered: `{password}` in the body; guest: header `X-Confirm-Delete: true`) | `Accounts::Erase` | `DELETE /konto` | 204 | 401, 422 |
| 13 | `GET /me/progress` | U | `Learning::ProgressSummary` | `GET /staerken` | 200 | |
| 14 | `GET /me/mastery` | U | `Learning::MasteryMap` | `GET /staerken` | 200 | |
| 15 | `POST /sessions` | U | `Learning::Session.start` | `POST /runden` | 201 | 409, 429 |
| 16 | `GET /sessions/current` | U | `Learning::Session.current` | `GET /` | 200 / 204 | |
| 17 | `GET /sessions/{id}` | U | | `GET /runden/:id/uebung` | 200 | 404 |
| 18 | `POST /sessions/{id}/next_item` | U | `Learning::Session.next_item` | `POST /runden/:id/weiter` | 200 | 404, 409, 503 |
| 19 | `GET /sessions/{id}/recap` | U | `Learning::Session.recap` | `GET /runden/:id/auswertung` | 200 | 404, 409 |
| 20 | `POST /items/{id}/answer` | U | `Learning::Session.submit` | `POST /runden/:id/antworten` | 200 | 404, 409, 422, 429 |
| 21 | `POST /items/{id}/report` | U | `Reports::Create` | `POST /fehler-meldungen` | 201 / 200 | 404, 422, 429 |
| 22 | `GET /topics` | P | `Grammar::Taxonomy` | (rendered in `/rangliste`, `/fortschritt`) | 200 | |
| 23 | `GET /rule_cards` | P | `Grammar::RuleCards` | `GET /regeln` | 200 | |
| 24 | `GET /rule_cards/{id}` | P | `Grammar::RuleCards.find` | `GET /regeln/:id` | 200 | 404 |
| 25 | `GET /leaderboards` | U | `Leaderboards::Query` | `GET /rangliste`, `/rangliste/themen/:slug`, `GET /gruppen/:id` | 200 | 404, 422 |
| 26 | `GET /groups` | U | | `GET /gruppen` | 200 | |
| 27 | `POST /groups` | U + name | `Groups::Create` | `POST /gruppen` | 201 | 403, 422, 429 |
| 28 | `POST /groups/join` | U + name | `Groups::Join` | `POST /gruppen/beitreten` | 200 | 403, 404, 429 |
| 28b | `GET /groups/preview?code=` | U | `Groups::Preview` | `GET /g/:code` | 200 | 401, 404, 429 |
| 29 | `GET /groups/{id}` | U (member) | | `GET /gruppen/:id` (also the group board) | 200 | 404 |
| 30 | `DELETE /groups/{id}/membership` | U (member) | `Groups::Leave` | `DELETE /gruppen/:id/mitgliedschaft` | 204 | 404 |
| 38 | `PATCH /me/password` | R | `Accounts::ChangePassword` | `PATCH /konto/passwort` | 204 | 401, 422, 429 |
| 39 | `POST /users/{id}/report` | U | `Reports::CreateNameReport` | `POST /fehler-meldungen` (kind name) | 201 / 200 | 404, 422, 429 |
| 40 | `DELETE /groups/{id}/members/{user_id}` | U (owner) | `Groups::Kick` | `DELETE /gruppen/:id/mitglieder/:user` | 204 | 403, 404 |
| 41 | `POST /groups/{id}/invite/rotate` | U (owner) | `Groups::RotateInvite` | `POST /gruppen/:id/einladung` | 200 | 403, 404 |
| 42 | `PATCH /admin/users/{id}` | A | `Admin::Users.update` (rename, lock) | `PATCH /admin/namen/:id` | 200 | 403, 404, 422 |
| 43 | `GET /admin/rule_cards` | A | `Grammar::RuleCards.admin_list` (unreviewed flag) | `GET /admin/regelkarten` | 200 | 403 |
| 31 | `GET /admin/reports` (`kind=sentence` or `name`) | A | `Reports::Queue` | `GET /admin/meldungen` | 200 | 403 |
| 32 | `GET /admin/exercises/{id}` | A | | `GET /admin/aufgaben/:id` | 200 | 403, 404 |
| 33 | `POST /admin/exercises/{id}/approve` | A | `Reports::Review.approve` | `POST /admin/aufgaben/:id/freigeben` | 200 | 403, 404, 409 |
| 34 | `POST /admin/exercises/{id}/reject` | A | `Reports::Review.reject` | `POST /admin/aufgaben/:id/verwerfen` | 200 | 403, 404, 409 |
| 35 | `POST /admin/topup` | A | `Content::TopUpJob.perform_later` | | 202 | 403, 422 |
| 36 | `GET /admin/pool` | A | `Content::Pool.stats` | `GET /admin/pool` | 200 | 403 |
| 37 | `GET /admin/generation_runs` | A | | `GET /admin/laeufe` | 200 | 403 |

**AC-45 note.** The Hotwire UI talks to its own HTML routes, not to `/api/v1`. The product guarantee behind AC-45 (the UI has no capability the API lacks) is enforced by (a) the single service layer, (b) the "HTML twin" column above and (c) a parity test: every `controller#action` in `config/routes.rb` outside `/api` and `/admin` HTML must be listed in `test/support/api_parity.yml` with the operationId that offers the same capability, and every operationId must exist in `docs/openapi.yaml`; a second test scans `app/javascript` for `fetch(`/`/api/v1` strings and fails if one is not an OpenAPI path. See architecture ADR-2.

---

## 2. Representative requests and responses

All examples use Bearer auth (`-H "Authorization: Bearer lk_..."`) but work identically with the cookie plus CSRF header.

### 2.1 Guest bootstrap

`POST /api/v1/auth/guest` (no body) ->

```json
201 { "user": { "id": "usr_7H2K9QXW4M3N8TBA", "kind": "guest", "role": "user", "email": null, "display_name": null,
                "level_estimate": null, "placement_done": false, "points_total": 0, "leaderboard_eligible": false,
                "created_at": "2026-10-15T18:04:11Z" },
      "token": "lk_Q8f3...", "token_type": "Bearer", "expires_at": "2027-11-18T18:04:11Z", "merged": null }
```

The web UI does the same **lazily at the first state-changing click** (`POST /runden`, "Üben"); `GET /` creates nothing, so crawlers and prefetchers cannot create guest rows. The cookie `lucke_token` (signed, permanent, HttpOnly, SameSite=Lax, Secure in prod) is set at that click (AC-39: one click, no wall).

### 2.2 Start a session

`POST /api/v1/sessions` ->

```json
201 { "session": { "id": "ses_5N2C...", "status": "in_progress", "size": 10, "answered": 0, "correct": 0,
                   "points_earned": 0, "placement": true, "started_at": "2026-10-15T18:04:12Z", "completed_at": null },
      "item": { "id": "itm_M4Q7...", "position": 1, "of": 10, "status": "served",
                "exercise": { "id": "ex_K9D2...", "sentence_before": "Ich gebe", "sentence_after": "ein Buch.",
                              "gap_marker": "___", "chips": ["klein", "der", "Mann"], "cefr": "A1", "tier": 2,
                              "has_umlaut": false, "domain": "alltag", "register": "neutral" } } }
```

The first item of a new learner is always A1 (AC-11). With an open session: `409 session_in_progress` (`details.session_id`); `{"abandon_current": true}` abandons it first.

### 2.3 Next item

`POST /api/v1/sessions/ses_5N2C.../next_item` -> `200` same shape as above (`item.position` advanced). If the current item is still unanswered, the same item and the same chip order are returned. After the 10th answer: `409 session_completed`.

### 2.4 Answer

`POST /api/v1/items/itm_M4Q7.../answer`

```json
{ "answer": "den kleinen Mann", "client_attempt_id": "5b1c3a1e-2d37-4f55-b1a3-0cf6c1f3a111", "time_ms": 8400 }
```

->

```json
200 { "attempt_id": "att_B7C1...", "verdict": "incorrect", "correct": false,
      "answer": { "given": "den kleinen Mann", "expected": "dem kleinen Mann",
                  "accepted_variants": ["dem kleinen Mann"], "full_sentence": "Ich gebe dem kleinen Mann ein Buch." },
      "diff": [ { "index": 0, "given": "den", "expected": "dem", "status": "wrong", "ok": false,
                  "ending_diff": { "common": "de", "given_tail": "n", "expected_tail": "m" } },
                { "index": 1, "given": "kleinen", "expected": "kleinen", "status": "ok", "ok": true, "ending_diff": null },
                { "index": 2, "given": "Mann", "expected": "Mann", "status": "ok", "ok": true, "ending_diff": null } ],
      "hint": null,
      "note": { "text": "Du hast „den“ geschrieben. Das ist Akkusativ. Bei „geben“ steht die Person im Dativ. Maskulin im Dativ: „dem“.",
                "source": "template", "error_pattern": "akk_for_dat" },
      "explanations": [ { "slot": 0, "given": "den", "expected": "dem",
                          "text": "„den“ ist Akkusativ maskulin (auch: Dativ Plural). Bei „geben“ steht der Dativ. Dativ maskulin: „dem“." } ],
      "show_rule_cards": true,
      "rule_cards": [ { "rc_code": "ART.DAT.M.DEF", "card_id": "ART.DAT", "slug": "ART.DAT", "title": "Der Dativ: Artikel",
                        "summary": "Wem gebe ich etwas? Die Person steht im Dativ.", "url": "/regeln/ART.DAT",
                        "api_url": "/api/v1/rule_cards/ART.DAT" } ],
      "mastery": [ { "rc_code": "ART.DAT.M.DEF", "mastery": 0.31, "delta": -0.08, "correct": false },
                   { "rc_code": "ADJ.DAT.M.WEAK", "mastery": 0.66, "delta": 0.05, "correct": true } ],
      "points": { "awarded": 0, "session": 0, "total": 14 },
      "points_breakdown": { "base": 0, "bonus": 0, "awarded": 0, "reason": null },
      "spelling_note": null,
      "progress": { "answered": 1, "of": 10, "correct": 0 },
      "session_complete": false, "recap_url": null, "replayed": false }
```

`explanations` (additive, rev 5): `[{ "slot": 0, "given": "keinen", "expected": "kein", "text": "„keinen“ ist Akkusativ maskulin (auch: Dativ Plural). Hier ist es das Subjekt: Nominativ. Nominativ maskulin: „kein“ (ohne Endung)." }, { "slot": 1, "given": "rot", "expected": "roter", "text": "„rot“ hat keine Endung. Nach „kein“ hat der Artikel hier keine Endung (Nominativ maskulin). Dann zeigt das Adjektiv sie: -er, wie bei „der“. Richtig: „roter“." }]`. One entry per wrong word (`slot` = `diff[].index`), in sentence order, each naming what the learner wrote (form, case/gender/number, all readings when the form is ambiguous), what the position needs and why, and the ending rule. `[]` for correct answers and for word-count/order errors. The HTML panel shows them as a list under "Warum?"; `note` is kept unchanged for compatibility and is the fallback when `explanations` is empty (e.g. replayed older attempts).

"Warum dieser Kasus?" (rev 4): a failed answer also carries `trigger` (`{kind, id, text}`: the exercise's own trigger sentence, e.g. „Bei „helfen“ steht die Person im Dativ.“; `null` when the exercise has none) and `government_card` (`{card_id, slug, title, summary, url, api_url, reviewed}` of the case-government card chosen from the trigger, see data-formats 5.2). The HTML panel shows the trigger sentence first, then the government card, then the form cards of `rule_cards`. Correct answers carry neither field. `RuleCard` gains `kind` (`rule_context` | `government`) and `see_also` (`[{id, title, url}]`).

ß (owner decision, bonus model): if the expected answer contains `ß`, typing `ß` gives `points_breakdown: {"base":2,"bonus":1,"awarded":3,"reason":"eszett_typed"}`; typing `ss` gives `verdict: "correct_transliterated"`, `correct: true`, `spelling_note: {"typed":"Strassen","expected":"Straßen"}` (when several tokens were typed with `ss`, the first is in `typed`/`expected` and the rest in `more: [{"typed":…,"expected":…}]`) and `points_breakdown: {"base":2,"bonus":0,"awarded":2,"reason":null}`. In all other cases `bonus` is 0 and `reason` null. Mastery is identical for both; `ae/oe/ue` earn no bonus and no reduction.

Correct with a typo (AC-4): `verdict: "correct_typo"`, `correct: true`, `hint: {"kind":"typo","text":"Fast richtig: schreibe „Freundin“."}`, `note: null`, `show_rule_cards: false`. Fully correct (AC-2/33): `note: null`, `hint: null` (or a capitalisation hint), `rule_cards` still lists the cards for the optional "Regel ansehen" link, `show_rule_cards: false`.
Blank answer: `422 {"error":{"code":"empty_answer","message":"Bitte schreib eine Antwort."}}`, no attempt row.
Replay with the same `client_attempt_id`: `200` with the stored body and `"replayed": true`; points are not awarded again (AC-49).
The 10th answer returns `"session_complete": true, "recap_url": "/api/v1/sessions/ses_5N2C.../recap"`.

### 2.5 Recap (`GET /sessions/{id}/recap`)

```json
200 { "session": { "id": "ses_5N2C...", "status": "completed", "size": 10, "answered": 10, "correct": 7, "points_earned": 9,
                   "placement": true, "started_at": "2026-10-15T18:04:12Z", "completed_at": "2026-10-15T18:09:40Z" },
      "correct": 7, "of": 10, "points_earned": 9, "perfect": false,
      "placement": { "level": null, "reliable": false },
      "message": "Geschafft! 7 von 10 richtig.",
      "mistakes": [ { "item_id": "itm_M4Q7...", "position": 1, "sentence_before": "Ich gebe", "sentence_after": "ein Buch.",
                      "full_sentence": "Ich gebe dem kleinen Mann ein Buch.",
                      "given": "den kleinen Mann", "expected": "dem kleinen Mann",
                      "rc_codes": ["ART.DAT.M.DEF"], "note": "Du hast „den“ geschrieben. ..." } ],
      "rule_cards": [ { "rc_code": "ART.DAT.M.DEF", "card_id": "ART.DAT", "slug": "ART.DAT", "title": "Der Dativ: Artikel",
                        "summary": "Wem gebe ich etwas? Die Person steht im Dativ.", "url": "/regeln/ART.DAT" } ],
      "improved": ["ADJ.NOM.F.WEAK"], "weakened": ["ART.DAT.M.DEF"],
      "continue": { "method": "POST", "path": "/api/v1/sessions" } }
```

With zero mistakes: `perfect: true`, `mistakes: []`, `rule_cards: []` and a positive `message` ("Alles richtig!", AC-38). `placement.level` stays null until `placement.reliable` (20 attempts, AC-12). The recap is frozen when the session completes (stored in `learning_sessions.recap`); `GET` of an abandoned session returns the partial recap.

### 2.6 Report ("Fehler melden"), policy of design gate decision 2

`POST /api/v1/items/itm_M4Q7.../report` `{ "category": "ambiguous", "note": "Auch „der“ möglich?" }` ->

```json
201 { "report": { "id": "rep_Z3...", "category": "ambiguous", "status": "open", "times_reported": 1 },
      "message": "Danke! Wir prüfen den Satz.",
      "hidden_for_you": true, "quarantined": false,
      "replacement": { "session": { "...": "..." }, "item": { "id": "itm_R8...", "position": 1, "of": 10, "status": "served", "exercise": { "...": "same rule-context, different sentence" } } } }
```

- The sentence is **hidden for the reporter immediately** (never served to them again) and, for an unanswered item, replaced by `replacement` of the same rule-context (`null` when the item was already answered).
- It is **quarantined for everyone** (`quarantined: true`, status `flagged`) once 2 distinct users reported it or 1 registered (non-guest) user did.
- **Reporting never erases misses**: a reporter's attempt on the item keeps counting for mastery and points. Only an admin rejection of the sentence excludes attempts on it.
- At most 20 report-based exclusions per user per day: beyond that the report is stored (`counted: false`, `hidden_for_you: false`, `quarantined: false`) and the response is still `201`.
- A repeat by the same user on the same exercise: `200`, `times_reported: 2`, no new queue entry (AC-61). Over 20 reports per hour: `429`.

### 2.7 Login, merge and the confirmation step (UX screen "Zusammenführen")

`POST /api/v1/auth/login` with header `Authorization: Bearer <guest token>` and body `{"email":"mara@example.org","password":"correct horse battery"}` (no `merge` key = "ask only if needed"):

| Situation | Result |
|---|---|
| Guest has no attempts | plain login, `merged: null`, `merge_pending: null` |
| Guest has progress, account has none | silent merge, `merged: {merged: true, ...}`, guest token revoked |
| **Both have progress** | login succeeds, **no data moves**: `merge_pending: {"guest_points":142,"account_points":560,"guest_attempts":31,"account_attempts":120}`; the guest token stays valid (web: kept in the signed `lucke_pending_merge` cookie for 30 min). The UI shows "142 + 560 = 702 Punkte". |
| `"merge": true` | merge immediately regardless |
| `"merge": false` | login only; the guest row is left alone and purged later |

```json
200 { "user": { "id": "usr_A1...", "kind": "registered", "...": "..." }, "token": "lk_new...", "token_type": "Bearer",
      "expires_at": "2027-01-13T18:20:00Z", "merged": null,
      "merge_pending": { "guest_points": 142, "account_points": 560, "guest_attempts": 31, "account_attempts": 120 } }
```

Then `POST /api/v1/auth/merge` (Bearer = the **account** token) with `{"guest_token":"lk_guest...","confirm":true}` ->
`200 {"user":{...},"merge":{"merged":true,"attempts":31,"points":142,"sessions":3,"rule_contexts_rebuilt":9}}`; `confirm:false` -> `200 {"merge":{"merged":false,...}}` and the pending state is dropped. Repeating a confirmed merge is a no-op that returns the stored summary (idempotent, `user_merges`). Sign-up needs no confirmation (the guest is promoted in place, `merged` is null and all progress is simply kept).

### 2.8 Leaderboard

`GET /api/v1/leaderboards?scope=topic&topic=dativ&period=week`

```json
200 { "scope": "topic", "period": "week", "topic": "dativ", "group_id": null, "week_key": "2026-W42",
      "period_start": "2026-10-11T22:00:00Z", "period_end": "2026-10-18T22:00:00Z", "total_participants": 940,
      "needs_display_name": false, "generated_at": "2026-10-15T18:10:00Z",
      "entries": [ { "rank": 1, "user_id": "usr_M4RA7K2Q9T3WX8BC", "display_name": "Mara", "points": 41, "is_me": false, "achieved_at": "2026-10-14T09:12:03Z" },
                   { "rank": 2, "user_id": "usr_T0M5N8V2R6HJ4DKE", "display_name": "Tom", "points": 30, "is_me": false, "achieved_at": "2026-10-13T20:01:44Z" },
                   { "rank": 2, "user_id": "usr_J0N4S7P3Q9GZ2FMA", "display_name": "Jonas", "points": 30, "is_me": false, "achieved_at": "2026-10-14T07:30:00Z" } ],
      "me": { "rank": 57, "user_id": "usr_Y4NN8C5E2KW7R3TB", "display_name": "Yann", "points": 3, "is_me": true, "achieved_at": "2026-10-15T08:00:00Z" } }
```

Rules: top `limit` (default 50, cut on the deterministic order, so rank numbers may repeat across the cut) plus `me` even outside the top; each entry carries the public `user_id` (for name reports and admin tools); users with 0 points in the scope/period do not appear (AC-52) and `me` is then null; users without display name never appear and get `needs_display_name: true` (AC-46); competition ranking, ties ordered by earlier `achieved_at` (time of the last scoring event in the scope/period; the user who reached the total first wins the tie-break), then user id (AC-56); `period=week` uses `week_key` of "now" in Europe/Berlin (AC-51), `period=all` has `week_key: null`. `scope=group` requires `group_id` and membership, else 404 (AC-54). Responses are cached 30 s per (scope, topic/group, period, week_key); `me` is computed per request.

### 2.9 Groups

`POST /api/v1/groups` `{"name":"Kurs B1 Dienstag"}` -> `201 {"group":{"id":"grp_...","name":"Kurs B1 Dienstag","member_count":1,"role":"owner","invite_code":"K7M2-QX9R","invite_url":"https://lucke.example/g/K7M2QX9R","created_at":"..."}}`.
Invite codes: 8 characters Crockford base32 (no I, L, O, U), shown as `XXXX-XXXX`, accepted case-insensitively with or without the dash. `POST /groups/join` `{"invite_code":"k7m2qx9r"}` (`code` is accepted as an alias, and `GET /groups/preview` accepts `invite_code` as an alias for `code`) -> `200 {"group":{...,"role":"member"}}`; invalid code -> `404 invalid_invite_code` with message „Dieser Einladungscode ist ungültig.“ (AC-53). Limits: 50 members and 10 groups per user.

### 2.10 Admin review

`GET /api/v1/admin/reports?status=open` -> `entries[]` each with `exercise` (full `AdminExercise` incl. `answers`, `rc_codes`, `validator_results`, `spec`) and `reports[]` (category, note, reporter id, time). `POST /admin/exercises/{id}/approve` re-activates (status `flagged` -> `active`, open reports resolved with `sentence_approved`); `POST .../reject` retires it for good (`retired`, reports resolved with `sentence_rejected`, attempts on it excluded from mastery, rebuild job queued) (AC-62).

### 2.11 Health

`GET /api/v1/health` -> `200 {"status":"ok","version":"2026.10.15+abc1234","time":"...","checks":{"database":"ok","queue":"ok","pool":"ok"}}`. 503 when the database is down; `queue: "down"` (last Solid Queue heartbeat older than 2 min) only degrades (`status: "degraded"`, still 200). `/up` is the cheap Rails liveness probe used by Docker/Fly/Render.

---

## 3. Authorization matrix

| Resource | Rule |
|---|---|
| Session, item, attempt, report | Only the owning user. Lookups are scoped (`current_user.learning_sessions.find_by!(public_id:)`); a foreign id is 404, never 403. |
| Exercise content in learner payloads | No answers, no RC codes before grading. |
| Rule cards, topics, health, openapi | Public. |
| Leaderboards | Any authenticated user (a guest cookie is enough); rows only for users with a display name. |
| Group | Member only. Non-member and unknown id are both 404. Invite code visible to members only. Create/join need a display name. |
| Admin | `users.role = 'admin'`, granted **only** with `bin/rails admin:grant EMAIL=... CONFIRM=1` (revoked with `admin:revoke`); no env-based grant. Guests cannot be admins. |
| `DELETE /me` | Own account. Registered users must send `{password}` in the body (re-authentication); guests send header `X-Confirm-Delete: true`. |

---

## 4. HTML routes and Turbo flows (web UI; paths follow `docs/03-ux.md`)

German paths for people, English controller names in code. All HTML controllers inherit `ApplicationController` (CSRF on, `ensure_identity` before_action, `lang="de"`). `turbo_native_app?` switches off chrome for Hotwire Native. UX screen ids in brackets.

| Method and path | Controller#action | Purpose and Turbo behaviour |
|---|---|---|
| `GET /` | `home#show` | [S1] Start. Creates **nothing** (the guest is created at the first `POST /runden`). One big "Üben" button, or "Weiter üben" + "Neue Runde starten" when a round is open (AC-37). One click reaches an exercise (AC-39). |
| `POST /runden` | `rounds#create` | Creates the guest identity + cookie if absent, then `Learning::Session.start` (binds item 1); 303 to `/runden/:id/uebung`. Param `abandon_current=1` for "Neue Runde starten". |
| `GET /runden/:id/uebung` | `rounds#exercise` | [S2] **Read-only** (rev 2). Shows the current unanswered item; after an answer and before "Weiter" it shows that item with its stored feedback and a "Weiter" form. Completed round: 303 to the recap. Abandoned/expired (7 days idle): the "Deine Runde ist beendet" state [S15]. |
| `POST /runden/:id/weiter` | `rounds#advance` | "Weiter" (`button_to`): `next_item` binds the next item (idempotent), redirect/Turbo Stream to the exercise page; after the 10th answer a 303 to the recap. Replaces the earlier GET link (no side effects on GET, no prefetch hazard). |
| `POST /runden/:id/antworten` | `answers#create` | Form fields `item` (public id), `answer`, hidden `client_attempt_id` (rendered once per item). Turbo Stream response: `update #feedback` (the persistent `role="status" aria-live="polite"` region, present in the DOM before content is inserted), `replace` the form by the sentence with the typed answer in the gap, focus to "Weiter" (`data-autofocus`). Blank answer: 422, form re-rendered with "Bitte schreib eine Antwort.", no attempt (AC-9). Last answer: "Weiter" leads to the recap. |
| `GET /runden/:id/auswertung` | `recaps#show` | [S5] Recap: n/10, points, mistakes with rule cards, level note once reliable, "Weiter üben" (`button_to POST /runden`), "Fertig für heute", perfect variant (AC-38). |
| `GET /fehler-melden?satz=:item_id` | `reports#new` | [S14] Sheet in `<turbo-frame id="modal">`/`<dialog>`, full-page fallback without JS; reachable by keyboard from exercise and feedback (AC-58). |
| `POST /fehler-meldungen` | `reports#create` | Stream: confirmation; for an unanswered item the exercise frame is replaced by the replacement item (AC-60). 429 shows the "Zu viele Meldungen" text. Category radio values are the API enum (`wrong_answer`, `unnatural`, `ambiguous`, `other`) with the German labels of the UX doc. |
| `GET /staerken` | `strengths#show` | [S6] Mastery map (`MasteryMap`) with a "Schwächen üben" button that simply starts a normal round (`POST /runden`). |
| `GET /regeln`, `GET /regeln/:slug` | `rule_cards#index/show` | [S7] Reviewed rule card (slug = card id or RC code), variant by the learner's level, `?stufe=B1` override; also opened inside a `<details>`/frame from feedback with a full-page fallback. |
| `GET /rangliste` | `leaderboards#show` | [S8] Query `zeitraum=woche|gesamt` (default `woche`). Tabs "Alle / Themen / Freunde" are links (Turbo Frame `board`, `aria-current`). |
| `GET /rangliste/themen`, `GET /rangliste/themen/:slug` | `leaderboards#topics/topic` | Topic list pills and a topic board (`scope=topic`). Empty topic state. |
| `PATCH /konto/name` | `accounts#update_name` | Name prompt on the board page and in the group flow (AC-46/47); errors for taken, not allowed, length. |
| `GET /gruppen`, `POST /gruppen` | `groups#index/create` | [S9] My groups + create form (needs a name; guests with a name may create). |
| `GET /gruppen/:id` | `groups#show` | Group board (`scope=group`, `zeitraum` toggle), code, share link, leave disclosure. Non-member: 404 page (AC-54). |
| `GET /g/:code` | `group_invites#show` | Invite landing (name and member count via `Groups::Preview`); "Beitreten" posts to `/gruppen/beitreten`; guests are asked for a name first. |
| `POST /gruppen/beitreten` | `group_memberships#create` | Join by code (form field). Invalid code: German error, nothing changes (AC-53). |
| `DELETE /gruppen/:id/mitgliedschaft` | `group_memberships#destroy` | Leave (AC-55). |
| `DELETE /gruppen/:id/mitglieder/:user`, `POST /gruppen/:id/einladung` | `group_members#destroy`, `group_invites#rotate` | Owner tools: kick a member, rotate the code (refreshes the 30-day expiry). Invite codes use the alphabet without I, L, O, U (example `K7M2-QX9R`). |
| `GET /registrieren`, `POST /registrieren` | `registrations#new/create` | [S10] Sign-up (email, password >= 10); promotes the guest; 303 to `/` still logged in; generic duplicate error (AC-43). |
| `PATCH /konto/passwort` | `accounts#update_password` | Change password (current + new). |
| `GET /anmelden`, `POST /anmelden` | `logins#new/create` | [S11] Login; applies the merge rules of section 2.7; if `merge_pending` redirects to `/konto/zusammenfuehren`. |
| `GET /konto/zusammenfuehren`, `POST /konto/zusammenfuehren` | `merges#show/create` | [S12] Confirmation "142 + 560 = 702 Punkte"; params `confirm=1|0`; idempotent; retryable error state. |
| `DELETE /abmelden` | `logins#destroy` | Logout (token revoked, cookie deleted; next visit creates a fresh guest). |
| `GET /konto`, `DELETE /konto` | `accounts#show/destroy` | [S13] Name, e-mail, install button (**registered users only**; guests see "Erst Fortschritt speichern"), logout, "Konto löschen" (re-authentication with the password; guests confirm; erases all data, `Accounts::Erase`). DSGVO data export is not in v1 (documented waiver). Theme is client-side only. |
| `GET /passwort/vergessen`, `POST /passwort/vergessen`, `GET /passwort/zuruecksetzen/:token`, `PATCH /passwort/zuruecksetzen` | `password_resets#*` | Forgot-password flow, **in v1**; never reveals whether the email exists. |
| `GET /admin/meldungen`, `GET /admin/aufgaben/:id`, `POST /admin/aufgaben/:id/freigeben`, `POST /admin/aufgaben/:id/verwerfen`, `GET /admin/pool`, `GET /admin/laeufe` | `admin/*` | S2 (SHOULD), admin only; mirrors endpoints 31 to 37, 42 and 43. Queue UI contract: sentence reports (quarantined first; approve/reject), name reports (rename, lock, dismiss), rule cards with the unreviewed flag, pool/budget, generation runs. |
| `GET /manifest.json`, `GET /service-worker.js` | `rails/pwa#manifest`, `rails/pwa#service_worker` | Rails 8 PWA routes (ERB templates in `app/views/pwa/`). |
| `GET /configurations/ios_v1.json`, `/configurations/android_v1.json` | `configurations#show` | Hotwire Native path configuration (future; static JSON). |
| `GET /impressum`, `GET /datenschutz` | `pages#imprint`, `pages#privacy` | Legal pages with clearly marked **placeholder text** the owner must replace; footer links on Start and Konto. Cookies listed honestly: `_lucke_session`, `lucke_token`, `lucke_pending_merge` (all functional); the theme lives in localStorage. |
| `GET /offline`, `/404`, `/500` | `pages#offline`, `errors#*` | [S15, S16] Cached offline fallback and calm error pages. |
| `GET /up` | Rails health | liveness. |

Turbo/DOM contract that the frontend must keep (integration tests assert it):
1. The exercise form has exactly: one sentence with one gap marker (`<span class="gap" role="img" aria-label="Lücke">`), the chip list (non-interactive `<ul>`), one `<input type="text" name="answer" lang="de" autocomplete="off" autocapitalize="off" autocorrect="off" spellcheck="false" enterkeyhint="go">` with a visible `<label>`, one submit button "Prüfen". `autofocus` on the input.
2. Feedback is rendered into the persistent `#feedback` region (`role="status" aria-live="polite"`) by Turbo Stream `update`; the "Weiter" control receives focus (`data-autofocus`) so Enter continues; Stimulus never steals focus from it afterwards. A Stimulus guard ignores `keydown` with `repeat` and the first 400 ms after the panel appears (a held Enter must not skip the feedback).
3. After "Weiter" the next exercise's input is focused. Chip order is stable per served item (`session_items.chip_order`), so a reload shows the same order.
4. Double submit is harmless: button disabled while the request runs and the server is idempotent by `client_attempt_id`.
5. `<html lang="de">`, all strings from `config/locales/de`, viewport meta, no horizontal scroll at 360 px, targets >= 44 px (UX uses 48 px).
6. Validation errors in a `role="alert"` region; forms use `novalidate` and server-rendered errors.
7. The service worker never caches HTML of app routes or any `/api` response (stale CSRF tokens, stale state); only fingerprinted assets, icons and `/offline`. It does not pre-fetch exercises (that would ship answer keys, as the UX doc also decided).

---

## 5. Screen data needs (from `docs/03-ux.md` section 7, mapped to the final API)

| Screen | Data | Final source |
|---|---|---|
| Identity bootstrap (every page) | actor kind, display name, points, level (null until reliable), unfinished round | `GET /me` (+ `GET /sessions/current`) |
| Start | `me` + current round summary | `GET /me`, `GET /sessions/current` |
| Übung | `Item` (sentence parts, scrambled chips, `has_umlaut`, position/of) | `POST /sessions`, `GET /sessions/current`, `POST /sessions/{id}/next_item` |
| Rückmeldung | `Feedback`: `answer.given/expected/accepted_variants`, `diff[]` with `status` and `ending_diff`, `hint` (spelling), `note`, `rule_cards[]` (`slug`, `title`, `rc_code`, `summary`), `points.awarded/session/total`, `progress` | `POST /items/{id}/answer` |
| Auswertung | `Recap` incl. `perfect`, `placement{level,reliable}`, mistakes with `sentence_before/after` | `GET /sessions/{id}/recap` |
| Fehler melden | `ReportRequest`/`ReportResult` incl. `replacement` | `POST /items/{id}/report` |
| Stärken | `MasteryMap` (`state` new/weak/mid/good/secure, `level` 0..4, counts, `due`; UI never shows decimals) sorted weakest first by the client or server (server order: weakest topic first), `Progress` | `GET /me/mastery`, `GET /me/progress` |
| Regelkarte | `RuleCard` | `GET /rule_cards/{id}` |
| Rangliste | `Leaderboard` incl. `total_participants`, `period_start/end`, `needs_display_name` | `GET /leaderboards` |
| Namenswahl | `PATCH /me` errors via `validation_failed` with `details.fields.display_name` codes `taken`, `not_allowed`, `length` | `PATCH /me` |
| Gruppen | `Group`, preview | `GET/POST /groups`, `POST /groups/join`, `GET /groups/preview`, `GET /groups/{id}`, `DELETE /groups/{id}/membership` |
| Konto/Anmelden/Zusammenführen | `AuthResult` with `merge_pending`, `MergeSummary` | `/auth/*` (section 2.7) |
| Einstellungen | `me` + email; theme client-side | `GET /me`, `DELETE /me` |

## 6. Mapping of the UX document's proposed endpoints to the final ones

| UX proposal | Final | Difference |
|---|---|---|
| `GET /rounds/current`, `POST /rounds`, `GET /rounds/{id}/exercise` | `GET /sessions/current`, `POST /sessions`, `POST /sessions/{id}/next_item` | "round" = `session`; fetching the next exercise is a POST in the API (it may bind a new item) and also `POST /runden/:id/weiter` in the HTML (`GET /runden/:id/uebung` only shows the current item, no side effects) |
| `POST /rounds/{id}/attempts` | `POST /items/{id}/answer` | keyed by item id, not exercise id |
| `GET /rounds/{id}/recap` | `GET /sessions/{id}/recap` | same |
| `POST /reports` | `POST /items/{id}/report` | |
| `GET /progress` | `GET /me/progress`, `GET /me/mastery` | split summary and map |
| `GET /rules/{slug}` | `GET /rule_cards/{id}` | |
| `GET /leaderboards/global`, `/topics/{slug}`, `/groups/{id}/leaderboard` | `GET /leaderboards?scope=&topic=&group_id=&period=` | one endpoint |
| `GET /groups/preview?code=` | same | added |
| `POST /auth/register` | `POST /auth/signup` | |
| `POST /auth/login` returning `merge_pending` | same | see 2.7 |
| `POST /auth/merge {confirm}` | same (+ `guest_token`) | |
| `POST /auth/logout` | `DELETE /auth/session` | |
| `PATCH /me` | same | |

## 7. Changes (build steps 0 and 1)

Implementation notes from the backend build. None changes a path, a method or a success shape; the additive and clarifying items are mirrored where noted.

1. **Cross-cutting statuses.** Every `/api/v1` route can answer 400 (unreadable JSON), 413 (body over 16 KB), 415 (non-JSON body), 429 (throttled), and 500 (the 501 stubs of the scaffold are gone). All use the standard Error envelope. The parity test validates these against the `Error` schema as global errors.
2. **`error.details.codes` (additive).** Validation errors carry `details.fields` (German messages) and, additionally, `details.codes` (machine codes such as `blank`, `taken`, `too_short`) per field. Clients keep reading `fields`.
3. **Change password with a wrong `current_password`** answers **422** `validation_failed` with the field error, not 401, so a signed-in client is never logged out by a typo.
4. **Extra throttles.** Besides the documented ones: signup per IP, password-reset requests per IP and per email, login per IP and per IP+email. Buckets are keyed on client IP plus email, or on a *validated* token only (never on a raw, unverified header), so an attacker cannot lock a victim out. The guest-creation ceiling is alert-only (`track`, instrumented), never a block. The client IP comes from `CLIENT_IP_HEADER` when `TRUSTED_PROXY=1`; otherwise from the socket.
5. **Public endpoints ignore invalid tokens.** `GET /health`, `GET /openapi.yaml` and the other public reads answer normally when an invalid or expired Bearer token is sent. Authenticated endpoints answer 401 `invalid_token`. A Bearer token always wins over the cookie and never falls back to it.
6. **CSRF on the API.** Only cookie-authenticated unsafe requests need `X-CSRF-Token`; Bearer requests are exempt.
7. **`generation_runs.kind`** is stored as a string union of the kinds named in the architecture (`generate`, `verify`) rather than a database enum, to stay portable between SQLite and Postgres.
8. **Ruby version.** The app runs on Ruby 3.3.6 (the container's version), not the 3.4 named in an early draft. `.ruby-version` records it.
9. **Naming.** The identity concern is `Identified` (controllers) plus `Authentication::Resolver` (service); it is the `Authenticated` concern of the architecture sketch.

10. **Integration pass (steps 6/7).** Behaviour fixed while wiring the controllers; no path, method or success shape changed except where stated.
    - Whole-sentence input in an answer (nothing recorded) is **422** `validation_failed` on `answer` (the hint text), like a blank answer (`empty_answer`).
      An answer longer than 200 characters, containing a control character (NUL etc.; tab/newline are whitespace) or invalid UTF-8 is **422** `validation_failed` on `answer`;
      a non-string `answer` (array/object) is **422** `empty_answer`. The HTML form behaves identically (422 re-render, nothing recorded).
    - `GET /sessions/current` returns `{ "session": ..., "item": null }` when every item of the open round is answered (the next one is bound by `next_item`).
    - HTML: a forbidden page is a **403** page, an anonymous visitor is redirected home; invalid invite code on the HTML join is a 422 re-render of `/gruppen`.
    - `PATCH /konto/name` creates the guest on the spot for a visitor without identity (throttled like `POST /auth/guest`), then honours `weiter_zu` (local paths only).
      The invite landing `/g/:code` and the board `/rangliste` create nothing (GET never creates an identity).
    - `POST /admin/topup` answers 202 `{ enqueued, budget }`; one job per call, with the generation cooldown and daily budget applying. `generation_runs.kind` also has `topup` and `manual`.
    - Routing: ids with dots (`/regeln/ART.DAT`, `/api/v1/rule_cards/ART.DAT`) need a segment constraint, otherwise ".DAT" is parsed as the format.
    - CSP: `style-src` carries the nonce so Turbo's progress-bar `<style>` is allowed (see 8.6).
    - Feedback `note.source` is always `template` (`llm` only with polishing); `exercise.domain` / `register` may be `null`.
    - **AC-60 (report of the current exercise).** An unanswered reported item is swapped in place. An *answered* reported item that is the newest of an open round gets the
      next slot bound to a replacement of the same rule-context, returned as `replacement` (position + 1); "Weiter" (`next_item`) then returns it. The attempt is untouched.
      A finished round has no replacement (`null`).
    - **Quarantine policy (owner-approved tweak).** One report quarantines alone only from a registered account older than 24 hours; younger registered accounts and guests need 2 distinct reporters.
    - **Neighbour fallback** serves a sentence of a neighbouring rule-context; the session item is bound to the RC the sentence belongs to and mastery is credited from the exercise's own tags only.
    - **Selector.** The first exercise of a new learner is always A1; the frame/noun windows also hold on the neighbour and repeat paths (relaxed in the order register, domain, noun, frame-in-session, frame-window);
      the same sentence text (before + `___` + after) is not served again within the 50-exercise window; the weak band for drilling is effective mastery below 0.55 (back-to-back sessions keep drilling).
    - Production boot requires `APP_HOST`; without SMTP the mailer logs mails (`:log` delivery method); `config.hosts` is `APP_HOST` (+ `/up` exempt).

## 8. Requests (from the frontend build, step 5)

Things the web UI needs from the controllers or API that are not there yet. The views are written against them; none changes an existing success shape.

1. **Controller render contract.** Every HTML action assigns `@screen` (a `Ui::*Screen`, see `app/presenters/README.md`) and renders the view of the same name; payload attributes are the JSON presenters' output unchanged. Failed form posts also assign `@field_errors` (`details.fields`); `ApplicationController#error_messages` already does.
2. **`PATCH /konto/name` (`accounts#update_name`)** should honour a `weiter_zu` param (a local path, validated) and redirect there after saving: the leaderboard and group name prompts post from other pages.
3. **Group manage view.** The UI links to `GET /gruppen/:id?ansicht=verwalten` (members, new invite code, remove member, leave/delete). There is no `/gruppen/:id/verwalten` route, so `groups#show` renders `Ui::GroupsScreen(mode: :manage)` for owners when the param is present.
4. **Name reports.** `reports#new` and `#create` must accept `kind=name` with `name=usr_...` (instead of `kind=sentence` with `satz=itm_...`), the category enums of `ReportCategory` per kind, and the optional `round_id` (so an answered item continues with `POST /runden/:id/weiter`).
5. **Rule cards index.** `GET /regeln` renders `Ui::RuleCardScreen(cards: [...])` with `{ id, title, cefr, url }` entries.
6. **Content-Security-Policy and Turbo.** Turbo's `ProgressBar` constructor always appends an inline `<style>`; under `style-src 'self'` the browser refuses it (one harmless console error per full page load; the bar is switched off). Either accept it or add `style-src` to `content_security_policy_nonce_directives` (Turbo reads the nonce from `csp_meta_tag`).

`explanations[].table` (additive, rev 6; only for determiner and adjective words): a case x gender grid `{ "caption": "Ohne Artikel", "headers": ["maskulin","feminin","neutral","Plural"], "rows": [{ "label": "Nominativ", "cells": [{ "text": "-er", "state": null }, …] }, …] }`. `state` is `"given"` for every cell the learner's word fits (an ending like -e fits several), `"expected"` for the right cell, otherwise `null`. The HTML panel draws it under the explanation, marking both states with a symbol and screen-reader text, not by colour alone.
