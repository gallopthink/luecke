# Release notes: Lücke v1 (release candidate)

Date: 2026-10-18. Branch `wt-devops`, forked from master `49307ef`. Written from the QA report (`docs/05-qa-report.md`, 2026-10-17), the later fix notes (`docs/05-qa-notes-integration.md`, `docs/STATE.md`) and a test run on this branch.

## Verdict

Not independently re-verified for release. The QA report's verdict was NOT YET (six majors). The adaptive/backend lane fixed D-1 to D-6, D-9 and D-11 afterwards, each with a regression test, and the content lane committed a change aimed at D-5, D-7 and D-12 (`110334f`). **No QA pass has been repeated since**, so the rows below show the QA result and, separately, what was fixed after it. Before a public launch, re-run the QA scripts in `script/qa/` (the first-exercise, variety and notes_a1 scripts measure D-2, D-3/D-4/D-5 and D-7) and the browser scripts.

## What is built

- Gap exercise: one sentence, one gap, base-form scrambled chips, typed full phrase; server-side checking with umlaut/ß transliterations, capitalisation leniency with a hint, bounded typo tolerance that never forgives a wrong ending or an umlaut slip.
- Adaptive engine: mastery per rule-context (153 contexts, A1 to C1), drill/frontier/review mix, in-flow placement, variety windows, 10-exercise sessions with recap and resume.
- Content: 749 linguist seed sentences, an offline mock generator, a validation pipeline, a Claude generator plus independent verifier behind a hard daily budget (default 0.50 USD), background top-up via Solid Queue.
- Feedback: German only, rule cards and a sentence-specific note; accessible and announced.
- Identity: guest-first, optional email + password sign-up with progress merge, cookie and bearer auth, password reset by mail, account deletion, `/api/v1` with OpenAPI (`docs/openapi.yaml`), installable PWA.
- Social: global, per-topic and friends-group leaderboards (weekly and all-time), display names with blocklist and name reports, group create/join/leave/kick/rotate code.
- Error reporting ("Fehler melden") with quarantine rules and an admin review queue (`/admin/meldungen`); admin role only via `bin/rails admin:grant`.
- Delivery (this branch): `Dockerfile` (Ruby 3.3.6, multi-stage, non-root, assets precompiled), `bin/docker-entrypoint`, `.dockerignore`, `docker-compose.yml`, `fly.toml`, `render.yaml`, `.github/workflows/ci.yml`, README.

## MUST features and acceptance criteria

QA result on 2026-10-17 per feature group, then the status after the later fixes. "Suite" = covered by automated tests only. Individual AC rows: `docs/05-qa-report.md` section 2.

| Feature | QA 2026-10-17 | Fixed afterwards (regression-tested, not re-QA'd) | Still open or limited |
|---|---|---|---|
| F1 Gap exercise and checking (AC-1 to AC-10) | AC-1 to 6, 9, 10 PASS; AC-7 PASS (partial); AC-8 FAIL (minor, tap targets) | AC-8 / D-1: links and choice rows now at least 44 px | AC-7: keyboard-only harness reported an empty focus trace, cause unconfirmed; re-check by hand |
| F2 Adaptive engine, pool, variety (AC-11 to AC-26) | FAIL: AC-11, 15, 16, 20, 21; AC-22 to 25 PASS (22, 25 suite); AC-26 not testable | AC-11 / D-2, AC-15/16 / D-3, AC-20/21 / D-4, D-5, D-6 | AC-26 (live budget) needs a real key; AC-25 live generation not run; D-14 placement oddities open |
| F3 German feedback (AC-27 to AC-33) | AC-27 to 29, 31 to 33 PASS (31, 32 suite); AC-30 FAIL (major, 68% of A1 notes left the A1 word list) | Content commit `110334f` adds an A1 note vocabulary check; effect not re-measured | D-13 misleading note for a weak ending open |
| F4 Sessions (AC-34 to AC-38) | PASS | none needed | none |
| F5 Identity, API, PWA (AC-39 to AC-45, AC-65, AC-66, AC-69 to AC-71, AC-73) | PASS; AC-65 and AC-66 partly (no Lighthouse), AC-73 emulated iOS only, AC-70 suite only | D-11 (500 on NUL byte in an answer) fixed: 422 | Lighthouse, real iOS device, browser account deletion not run |
| F6 Leaderboards (AC-46 to AC-56, AC-72, AC-74, AC-75) | PASS; AC-48, 51, 56, 74 suite only | none needed | D-10: ß feedback lists only the first ß token and shows "Punkte: +2 Punkte"; not fixed |
| F7 Error reporting (AC-57 to AC-64, AC-68) | AC-60 FAIL (minor); others PASS (61 partial) | AC-60 / D-9: answered, reported exercise gets a same-RC replacement; report policy tweak | AC-61 daily exclusion notice not run in a browser |

Counts in the QA report: PASS 62 of 75 (19 suite-only), FAIL 8 (AC-8, 11, 15, 16, 20, 21, 30, 60), not testable here 2 (AC-26, AC-65 partly). Of the eight, the code fixes above address seven; AC-30 depends on the content change. After the fixes the suite is 744 runs, 91641 assertions, 0 failures, 0 errors, 0 skips on SQLite (run on this branch, 2026-10-18). The same suite ran green on PostgreSQL 16 earlier (725 runs at the time, per `docs/05-qa-notes-integration.md`).

Should-have items: S2 admin review queue built; S3 mastery overview built; S4 password reset built (mails go to the log until SMTP is set); S1 offline depth was not assessed in the QA report (only manifest, icons and service-worker registration were checked).

## Known gaps and defects

- Not re-measured since the fixes: D-2 to D-7, D-12 (see Verdict).
- Open from the QA report: D-8 validation summary lacks field names (frontend copy); D-10 ß feedback; D-13 note for a weak ending; D-14 placement estimate; D-15 seeds 0701/0714 reported as rejected in one check while `grammar:check` shows 0 errors (the seed run here loaded 749 with 0 failed; the QA run had 747 with 2 rejected, so this may be fixed); D-16 API parameter names `invite_code` vs `code`.
- 34 rule-contexts had fewer than 20 mock sentences (frame supply exhausted, mostly pronouns). On the dev database of this branch, 1013 active sentences (749 seed, 264 mock) across 152 of 153 contexts, with a minimum of 2 per context; `content:topup PLAN=1` lists 136 contexts below the low-water mark. Production starts with the seed bank only unless `MOCK_FALLBACK=true` or a Claude key is set, so thin contexts will repeat sentences sooner than in a demo.
- Mock sentences were judged unnatural in 16 of 30 sampled items (QA section 5). Production default has the mock fallback off for this reason.
- Rule cards, 22 nouns (`verified: false`) and the conservative `gen_sg` variants are not native-reviewed (`docs/04-grammar-notes.md` section 9). `grammar:check` prints 20 warnings, such as `rulecards PRON.REL: not reviewed`.
- HTML 429 is rack-attack's plain text rather than the UI state. Mastery page is long on a phone.
- Tested only on SQLite plus one earlier PostgreSQL run; production-mode boot against Postgres with Solid Queue tables, and performance on Postgres, were not verified (QA notes).
- Single-instance design: rate-limit counters and the leaderboard cache are in-process. Do not scale out or set `WEB_CONCURRENCY` above 0 without changing that.
- No DSGVO data export (documented waiver). Email is not verified at sign-up.
- Repository hygiene: `script/grammar/__pycache__/*.pyc` files are tracked in git; add them to `.gitignore` and remove them from the index.

## Deployment status (this branch)

Written but **not built or deployed**: the build environment has the Docker client but no daemon (`docker info` fails), no flyctl, no Render access.
Checked: `docker compose config -q` passes; YAML of `ci.yml`, `render.yaml`, `docker-compose.yml` parses (Ruby Psych); `fly.toml` parses (Python tomllib); `bin/docker-entrypoint` passes `bash -n`; README commands for setup, tests, `grammar:check`, `content:topup PLAN=1`, `admin:grant` (no CONFIRM), `pool:stats` ran against the development database.
Not checked: `docker build`, `docker compose up`, `assets:precompile` in production mode, the entrypoint's `db:prepare` against Postgres, Fly and Render configs against the platforms, the GitHub workflow on GitHub (the PostgreSQL job in particular), and the `bundle install` step with the lockfile's Bundler 4.0.23 inside the Ruby 3.3.6 image.
Client IP behind Render is unverified (see README); `render.yaml` leaves `TRUSTED_PROXY=0`.

## Open questions for the owner

1. **SMTP**: which provider and sender? Without `SMTP_ADDRESS`, password-reset mails are only written to the log, so users cannot reset passwords. Set `SMTP_*` and `MAIL_FROM` (and SPF/DKIM for that domain).
2. **Impressum and Datenschutz text**: `/impressum` and `/datenschutz` show clearly marked placeholder text (`config/locales`, `ui.legal.*`). Who supplies the real text, and is the functional-cookies-only position (session cookie, guest token, pending-merge cookie, theme) confirmed? Required before a public launch in Germany.
3. **Native review of the rule cards**: who reviews the rule cards (`reviewed: true`), the 22 unverified nouns and the `gen_sg` variants, and who works the reported-sentence queue? The brief's review step was skipped at the design gate; native speaker review of the rule cards is still outstanding.
4. **Group-owner leave flow**: today, when the owner leaves a group, ownership passes to the longest-standing member without asking anyone, and the last member leaving archives the group (`Groups::Leave`). Is that acceptable, or should the owner choose a successor or be blocked from leaving until they do? The UX spec has no screen for this.
5. **Model prices**: supply the `LLM_PRICES` pair for `claude-sonnet-5-5` (and for the verifier model if different). Until then no Claude call is made, whatever `ANTHROPIC_API_KEY` says.
6. **Mock fallback in production**: keep it off (default; thin contexts repeat sooner) or turn it on for a demo (`MOCK_FALLBACK=true`, with the unnatural-sentence caveat)?
7. **Hosting**: Fly.io or Render, and the public host name for `APP_HOST`.

## Next steps

1. Run `docker compose up --build` on a machine with Docker and play a round; fix whatever the first build shows.
2. Deploy to a staging app first; check `/up`, a guest round, sign-up, password reset mail, `admin:grant`, the top-up job with a key and a tiny budget.
3. Repeat the QA scripts against the current master (D-2 to D-7, D-12, plus the browser scripts) and update `docs/05-qa-report.md`.
4. Fix the remaining minors (D-8, D-10, D-13, D-14, D-16) and the AC-7 manual check.
5. Owner answers above, then replace the legal placeholders.
