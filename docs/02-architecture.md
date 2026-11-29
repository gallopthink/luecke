# Architecture: Lücke (German grammar trainer)

Status: final v1, **revision 2 (design-gate decisions applied, 2026-10-16)**. Section 13 lists every change of revision 2 and wins over any older sentence it contradicts (older sentences were patched where cheap).
Inputs: `docs/00-brief.md` (authoritative), `docs/00-assumptions.md` (A-n), `docs/01-product-brief.md` (AC-1 to AC-67), sandbox findings of `docs/02a-stack-options.md` (its FastAPI recommendation is superseded and ignored).
Companions: `docs/api-contract.md`, `docs/openapi.yaml`, `docs/data-formats.md`. `docs/03-ux.md` (UX concept, finished while this was written) is reconciled: HTML routes follow its German route map; deltas are listed in `docs/api-contract.md` section 6. The UX wireframes are in `docs/design/`.

## 0. Decisions in ten lines

1. **One Rails 8.1.4 monolith** (Ruby 3.4.11): Hotwire (Turbo + Stimulus, importmap, Propshaft, plain CSS, no Node) for the web UI **and** a versioned JSON API `/api/v1`. Both are thin adapters over the same service objects.
2. **SQLite in dev/test, Postgres in production**, one ORM, one set of migrations, one database (Solid Queue tables live in the primary DB). Portable schema only (no PG arrays/jsonb/citext, no raw dialect SQL).
3. **Deterministic core in plain Ruby (`lib/`)**: `Grammar::Inflector` computes every answer key and every rule tag from `data/grammar/*.yaml`; `Content::AnswerChecker` grades; `Learning::Mastery` does the math. The LLM never decides a key.
4. **Hybrid content**: spec -> generator (Claude via Net::HTTP, or offline mock) -> validator pipeline -> tagged pool. Learners are served from the pool only. Solid Queue top-up job under a daily USD budget (default **0.50 USD**).
5. **Identity**: every visitor is a user row. Guests hold an opaque token (signed permanent cookie in the web UI, bearer token for native). Sign-up promotes the guest row in place; login to an existing account merges the guest into it by replaying attempts (idempotent).
6. **Mastery**: per user x rule-context Beta-style evidence with per-attempt forgetting, time-decay retention and a stability-based due date; hierarchical back-off to the rule level. Sessions are 10 slots (drill / frontier / review / placement) bound lazily to exercises under hard variety constraints.
7. **Leaderboards**: SQL aggregates over `points_events` (+ denormalised topic rows), ISO week keys in Europe/Berlin, cached 30 s; only users with a display name appear.
8. **Tests**: Minitest 5 + fixtures + integration tests (HTML and API, API validated against `docs/openapi.yaml` with json_schemer); browser system tests are written but run only where Chrome + driver exist (unknown here).
9. **PWA** with Rails 8 manifest/service-worker routes; **German-only UI** through I18n locale files; **Hotwire Native ready** (path configuration, `turbo_native_app?`, bridge-free pages).
10. **Deploy**: one Docker image (Thruster + Puma + Solid Queue in Puma), Fly.io or Render with managed Postgres; Dockerfile, `fly.toml`, `render.yaml`, `docker-compose.yml` specified here but cannot be built in the build environment.

---

## 1. Build environment facts and what they force

Verified by the orchestrator (build env) and by me (rubygems, 2026-10-15; the cloud container can reach rubygems.org through its proxy).

| Fact | Consequence |
|---|---|
| Rails app is built and tested on the user's machine environment (arm64 Linux): Ruby 3.4.11 + Rails 8.1.4 under `$HOME/tools/ruby/ruby-3.4.11/bin` (`source env.sh`); repo root = Rails root (repo name `lucke`) | No `app/` wrapper. The agent docs mention `app/data/grammar`; **the data folder is `data/grammar/` at the repo root** (`docs/data-formats.md`). |
| No Postgres server | Dev, test and CI-in-this-env use SQLite. `pg` is in the `production` bundle group only; `bundle config set --local without production` in the build env. PG-specific bugs can only be caught in a real deploy or a CI with a PG service: see risk R-2 for the mitigation list. |
| No openssl/yaml dev headers, no root/apt | Only gems with precompiled platform builds or without C deps are safe. Prefer: `sqlite3` (ships precompiled arm64-linux gems), `nokogiri` (precompiled). `bcrypt`, `puma`, `bootsnap`, `nio4r`, `websocket-driver`, `msgpack` compile small C extensions and need only `gcc`+`make`+ruby headers, **not** libyaml/openssl headers. **Smoke test first** (section 10, step 0): `ruby -ryaml -ropenssl -e 'puts :ok'`, `gcc --version`, `bundle install`. If `bcrypt` cannot compile, stop and tell the orchestrator (fallback: `ActiveModel::SecurePassword` with a PBKDF2 wrapper over stdlib OpenSSL, 600k iterations; not chosen unless needed). |
| No Docker daemon | `Dockerfile`, `docker-compose.yml`, `fly.toml`, `render.yaml` are written and reviewed but **unverified**; say so in the QA report. |
| Chrome / chromedriver availability unknown (in the cloud container a `chromedriver` exists at `/opt/node22/bin`, no browser binary) | System tests are written but auto-skip when no browser; every AC has a non-browser test where possible (section 8). |
| Rubygems reachable from the user's device | Versions below are verified; if blocked in some environment, say "unverified". |

### 1.1 Verified gems (rubygems API, 2026-10-15)

| Gem | Latest verified | Use / decision |
|---|---|---|
| rails | 8.1.4 | pinned `~> 8.1.4` |
| turbo-rails 2.0.23, stimulus-rails 1.3.4, importmap-rails 2.2.3, propshaft 1.3.2 | verified | Hotwire without a JS build step |
| puma 8.0.2, thruster 0.1.27 | verified | server, HTTP/2 + asset caching proxy (Rails 8 default) |
| sqlite3 2.10.0 | verified | dev/test only |
| pg 1.7.0 | verified | `group :production` only |
| solid_queue 1.7.0 | verified (depends activejob/activerecord >= 7.1, fugit, thor) | background jobs + recurring tasks |
| solid_cache 1.0.10, solid_cable 4.1.0 | verified | **not used in v1**: no realtime push (boards poll), cache = in-process `memory_store` on a single machine; add Solid Cache when running more than one instance |
| bcrypt 3.1.22 | verified | `has_secure_password` |
| rack-attack 6.8.0 | verified | throttling |
| rails-i18n 8.1.0 | verified | German framework translations |
| i18n-tasks 1.1.2 | verified | missing/unused key check in CI |
| lograge 0.15.1 | verified | one-line JSON request logs |
| **anthropic 1.79.0** | verified: official SDK (`anthropics/anthropic-sdk-ruby`, runtime deps base64, connection_pool, opentelemetry-api, standardwebhooks) | **Not used in v1**: a 120-line `Net::HTTP` client covers the single endpoint we need, has zero extra deps, is trivially stubbed with WebMock and keeps usage/cost accounting in our hands. The gem is the documented upgrade path (`Content::Generators::Claude::Client` is the only file to change). |
| minitest 6.0.6 is the newest | verified | **pin `minitest ~> 5.25`**. Rails 8.1 declares `minitest >= 5.1` only, so Bundler would pick 6.x; compatibility of Rails 8.1's test runner with minitest 6 is unverified, so avoid it. |
| webmock 3.34.0, capybara 3.40.0, selenium-webdriver 4.51.0, axe-core-capybara 4.14.0, json_schemer 2.5.0 (supports OpenAPI 3.1), simplecov 1.3.2, climate_control 1.2.0 | verified | test group |
| brakeman 8.1.0, rubocop-rails-omakase 1.1.0, bundler-audit 0.9.3 | verified | dev/test hygiene |
| committee 5.6.4, openapi_first 4.2.0, rswag 2.17.0 | exist | **not used**: 3.1 behaviour of the first two unverified in practice, rswag generates specs from tests (contract drift is exactly what a hand-written file avoids). We validate with `json_schemer` directly. |
| cuprite 0.18 (needs Chrome, no driver), damerau-levenshtein 1.3.3 | exist | not used; Damerau-Levenshtein (OSA) is 20 lines of Ruby |

---

## 2. Architecture decision records

### ADR-1 Rails monolith, Hotwire-first web UI plus a versioned JSON API on shared services
- **Context.** Owner decision: Rails 8 + Hotwire + Postgres; a native app (Hotwire Native or fully native) later without backend changes; API-first with OpenAPI.
- **Decision.** One app. `app/controllers/*` (HTML + Turbo Streams) and `app/controllers/api/v1/*` (JSON) are both < 25 lines per action: authenticate, authorise (scoped lookups), call one service, render. Services return plain Ruby result objects (`Data.define`); `app/presenters/*` turn results into hashes used by the API and by view helpers, so JSON and HTML show the same facts. No GraphQL, no separate SPA, no Jbuilder (presenters are plain Ruby, easier to unit-test and to keep in sync with OpenAPI).
- **Consequences.** (+) one deploy, one auth, server-rendered feedback (no client grading logic, so the answer key never reaches the browser). (-) Two adapters per capability; mitigated by the parity test (ADR-2).

### ADR-2 API parity instead of "the UI calls the API" (deviation from the wording of AC-45)
- **Context.** AC-45 says UI network calls must be a subset of OpenAPI paths. That wording assumes an SPA. In a Hotwire app the browser talks HTML to HTML routes.
- **Decision.** The product guarantee is kept differently and tested: (1) every user-facing capability is implemented once in a service and exposed twice (table "HTML twin" in `docs/api-contract.md`); (2) `test/support/api_parity.yml` maps every non-API route (`controller#action`) to the OpenAPI `operationId` with the same capability, and a test fails on unmapped routes or unknown operationIds; (3) any JavaScript `fetch` (e.g. optional prefetch of the next item or the PWA install flow) may only target `/api/v1` paths and a test greps `app/javascript` for violations; (4) the API accepts the web cookie (with CSRF header) so those fetches need no second login.
- **Open question for the product owner** (section 12): accept this reading of AC-45.

### ADR-3 Database: SQLite in dev/test, Postgres in production, one database
- **Decision.** `config/database.yml`: development/test `sqlite3` (`storage/*.sqlite3`), production `postgresql` from `DATABASE_URL`. **No multi-database split**: Solid Queue's tables are created by a normal migration in the primary DB (the generator output `db/queue_schema.rb` is converted to `db/migrate/…_create_solid_queue_tables.rb`; `config.solid_queue.connects_to` is removed). Rationale: one managed Postgres on the PaaS, identical code paths in all environments, no `cache`/`cable` databases because those gems are unused.
- **Portability rules (enforced in review and by a test that boots the schema on SQLite and lints `db/schema.rb`)**: only `string`, `text`, `integer`, `bigint`, `float`, `boolean`, `datetime`, `date`, `json` columns (`json`, not `jsonb`; never queried inside, only read/written whole); no arrays, enums, citext, `uuid` defaults; check constraints and **partial unique indexes** are allowed (supported by both); case-insensitive uniqueness through normalised key columns (`display_name_key`, `identities.uid`); no raw SQL except `ORDER BY RANDOM()` (valid in both) and portable aggregates (`SUM`, `COUNT`, `MAX`, `GROUP BY` listing every selected column, because PG is strict); ranks are computed in Ruby for the top N and by `COUNT(*)` subqueries for "my rank" (no window functions). Time stored UTC (`config.time_zone = "Berlin"` for display; week keys computed explicitly).
- **Consequences.** Production-only defects (e.g. `GROUP BY`, sort collation of umlauts: PG sorts per DB collation, SQLite by binary) are caught late: R-2.

### ADR-4 Identity and authentication
- **Decision (guest).** Every visitor is a `users` row (`kind = guest`). The web UI sets the cookie `lucke_token` = `cookies.signed.permanent` holding an opaque random token (`lk_` + 32 random bytes, URL-safe base64); the DB stores only `SHA256(token)` in `auth_tokens` (`purpose = guest`, sliding expiry 400 days). HttpOnly, SameSite=Lax, Secure in production (AC-39). The same token works as `Authorization: Bearer` so native clients and tests use one mechanism (`POST /auth/guest`).
- **Decision (accounts).** `identities(provider='password', uid=<normalised email>, password_digest)` with `has_secure_password` (bcrypt). Rules: email normalised (NFKC, strip, downcase) and unique; password 10 to 72 **bytes** (bcrypt truncates at 72; reject longer instead of silently truncating); no composition rules (A-10); sign-up and login are rate limited; login errors are generic (`invalid_credentials`) and a dummy bcrypt compare is run for unknown emails to flatten timing. Password reset is **in v1** and uses `generates_token_for :password_reset` (stateless, **1 hour**, invalidated when the digest changes) and a mailer; delivery config is env-driven. Session tokens (`purpose = session`, 90 days sliding, re-issued on login) are revoked on logout, password change and password reset.
- **Decision (promote vs merge).**
  - *Sign-up from a guest*: the guest row **is promoted** (`kind` -> `registered`, identity attached, new session token issued, guest token revoked). No data moves, so "totals equal P" (AC-41) holds trivially and double counting is impossible. The "guest identity retired" is the revoked guest token.
  - *Login to an existing account while holding a guest identity*: **merge** guest G into account A (algorithm in section 6.5), with the UX confirmation step: guest without progress -> no merge; account without progress -> silent merge; **both have progress** -> login succeeds, the response carries `merge_pending {guest_points, account_points, ...}` and nothing moves until `POST /auth/merge {confirm}` (web: `/konto/zusammenfuehren`, with the guest token parked in a 30-minute signed `lucke_pending_merge` cookie). Explicit `merge: true|false` on login skips the question. Declining leaves the guest row untouched (purged later).
  - *Login with a clean browser/no progress*: no merge.
- **Display name** (A-11): optional at sign-up. A user (guest or registered) appears on a board only if `display_name` is set (2 to 20 chars, NFKC, unique case-insensitively via `display_name_key`, profanity blocklist `data/grammar/blocklist_de.txt` (linguist-owned), no URLs/emails). This applies to registered users too, to keep one rule.
- **Authorization.** Section 7.2.
- **Alternatives rejected.** Rails 8 `bin/rails generate authentication` (cookie session only; we need bearer + guests); Devise (heavy, same problem); JWT (cannot revoke, no need).

### ADR-5 Background work with Solid Queue (single container)
- **Decision.** `solid_queue` runs inside Puma (`SOLID_QUEUE_IN_PUMA=1`, Puma `plugin :solid_queue`) on the primary DB. Queues: `default` (maintenance), `generation` (1 worker thread). Recurring tasks in `config/recurring.yml`: `Content::TopUpScanJob` every 30 min, `Maintenance::ReapGenerationRunsJob` every 10 min, `Maintenance::ExpireSessionsJob` hourly (in-progress sessions idle > **7 days** become `abandoned`; a started round stays resumable for 7 days), `Maintenance::PurgeGuestsJob` daily (guests with 0 attempts and `last_seen_at` < 14 days; guests with progress are kept 400 days after last seen), `Maintenance::PurgeTokensJob`, `Maintenance::PurgeRejectedCandidatesJob` (rejected candidates > 30 days), Solid Queue's own finished-job cleanup.
- **Top-up job design.** `Content::TopUpJob.perform_later(rc_code:, count:, reason:)` with `limits_concurrency to: 1, key: ->(rc_code:, **) { rc_code }, duration: 15.minutes` (de-duplicates the enqueue that the selector fires on every supply fallback). Whole job is idempotent; a crash at worst wastes a budgeted LLM call. Budget guard in section 6.7.
- **Alternatives.** Sidekiq/Redis (extra infra, rejected); in-process threads (loses jobs on restart).
- **Consequences.** Jobs and web share one process on a 1 GB machine (set `RAILS_MAX_THREADS=5`, DB pool = threads + 3). If load grows, run `bin/jobs` as a second process/machine; no code change.

### ADR-6 Pure core in `lib/`, orchestration in `app/services`
- **Decision.** Code that is pure Ruby (no ActiveRecord, no Rails constants) lives in `lib/` (autoloaded by Zeitwerk via `config.autoload_lib`): `Grammar::*`, `Content::AnswerChecker`, `Content::Diagnosis`, `Content::ChipScrambler`, `Content::Tier`, `Learning::Mastery`, `Learning::Scheduler`, `Learning::Points`, `Learning::Plan`. Code that touches the DB lives in `app/services` under the same namespaces (Zeitwerk merges namespaces across roots). A test (`test/lib/purity_test.rb`) fails if a file under `lib/` mentions `ActiveRecord`, `ApplicationRecord`, `Rails.` or `ActiveSupport::` other than allowed core extensions (`ActiveSupport` is permitted for `String#squish` etc. only via `require "active_support/core_ext/string"`).
- **Why.** The riskiest component (answer keys, typo rules, mastery maths) must be testable with thousands of cases in milliseconds and without a database, and extractable to a gem later.

### ADR-7 Claude integration with plain Net::HTTP, tool-use for structured output, hard budget
- **Decision.** `Content::Generators::Claude::Client#messages(system:, messages:, tools:, tool_choice:, model:, max_tokens:)` POSTs to `https://api.anthropic.com/v1/messages` with headers `x-api-key`, `anthropic-version: 2023-06-01`, `content-type: application/json`; open timeout 5 s, read timeout 60 s; retries (max 3, exponential backoff with jitter) on 429/5xx/529 and network errors; returns `Response(content, tool_input, usage{input_tokens, output_tokens}, model, request_id)`. Structured output via a forced tool call (`tool_choice: {type: "tool", name: "submit_sentences"}`), validated against our JSON schema; free text is never parsed. Generation and verification use two prompts and (if configured) two models: `ANTHROPIC_MODEL` (default `claude-sonnet-5-5`, owner-approved) and `ANTHROPIC_VERIFIER_MODEL` (default: same model as the generator with an independent prompt, `weak_independence: true` recorded in validator results; a cheaper model is recommended for the verifier). API key only from `ENV["ANTHROPIC_API_KEY"]`; never logged; exceptions are scrubbed of headers.
- **Budget (rev 2).** `Content::Budget`: `GENERATION_DAILY_BUDGET_USD` (default **0.50**), day = Europe/Berlin date. Prices are **per model** (`LLM_PRICES`, JSON `{"<model id>": {"in_usd_per_mtok": X, "out_usd_per_mtok": Y}}`; no price is hard-coded; a model without a price entry is never called). **Every** LLM call (generation, second-pass verification) goes through `Budget.with_reservation(model:, max_in:, max_out:) { ... }`: a `generation_runs` row (`kind` = `generate`/`verify`/`polish`) is inserted first with the worst-case cost (input estimate + `max_tokens` x output price) and counted against the day immediately. On success the row is settled to actual usage; on timeout, network error or any failure **the reservation is kept** (the provider may have billed) until the reaper decides. `Maintenance::ReapGenerationRunsJob` (every 10 min) finds `running` rows older than 15 min, sets them `failed` with `cost_micros` = reservation (never released automatically; an admin can release one by hand with a note). The check "spent + reserved + this reservation <= limit" and the insert happen in one transaction; concurrency is 1. At the cap: no calls (`skipped_budget`), learners unaffected (AC-26).
- **Feedback notes** never call the LLM on the request path by default (template always). LLM polish was removed in revision 3 (no `FEEDBACK_LLM_POLISH`, no `polish` budget kind); the template is the only source.

### ADR-8 Answer keys are computed, never trusted
See sections 6.1 and 6.7. The LLM proposes sentence + gap lemmas + features; `Grammar::Inflector` derives the answer key, the chips and the rule-context tags; any disagreement rejects the candidate (AC-10, AC-25). Seed sentences are verified the same way at load time.

### ADR-9 Mastery model, scheduling and selection
Beta-evidence per rule-context with forgetting, retention decay and stability-based due date; parent back-off; session slots bound lazily; tier ladder per rule-context. Section 6.2 to 6.4. Parameters live in `config/learning.yml`; the adaptive-engine engineer owns tuning and `docs/07-adaptive-engine.md`; the interfaces in section 4 are fixed.

### ADR-10 Leaderboards from SQL aggregates, not a stream
`points_events` (one row per correct attempt) + `points_event_topics` (one row per grammar topic touched) + `users.points_total`. Weekly = `SUM(points)` where `week_key = ?` (ISO week of Europe/Berlin written at insert time), so the "reset" at a new week needs no job (AC-51). 30 s in-process cache. Section 5.3.

### ADR-11 PWA
Rails 8 PWA files: `app/views/pwa/manifest.json.erb` and `service-worker.js` (routes `get "manifest" => "rails/pwa#manifest"`, `get "service-worker" => "rails/pwa#service_worker"`, served at `/manifest.json` and `/service-worker.js`). Manifest (values from `docs/03-ux.md` section 11): `name` "Lücke – Deutsch üben", `short_name` "Lücke", `lang` "de", `start_url` "/?source=pwa", `scope` "/", `display` "standalone", `background_color` = `--c-bg` (light), `theme_color` = `--c-primary` (plus a second `<meta name="theme-color" media="(prefers-color-scheme: dark)">`), icons 192 and 512 (`purpose: any`), a maskable 512 and an Apple touch icon 180 (AC-65). Install hint (Stimulus `install` controller on `beforeinstallprompt`) only after >= 1 completed round. Layout: `<link rel="manifest">`, `<meta name="theme-color">`, apple touch icon, `<script>navigator.serviceWorker.register("/service-worker.js")` through importmap. Service worker (S1 depth is a SHOULD): precache `/offline` and the fingerprinted CSS/JS/icons, cache-first for `/assets/*` and `/icons/*`, **network-only for everything else**; navigations that fail show `/offline`. It never caches HTML of app routes or any `/api` response (stale CSRF tokens, answer keys, session state). Installability is checked by Lighthouse in the production build over HTTPS (manual/CI step; a static test asserts manifest fields and icon files exist).

### ADR-12 Testing stack
Minitest 5 + fixtures + `ActionDispatch::IntegrationTest` for HTML and API; pure unit tests for `lib/`; WebMock for all HTTP (`WebMock.disable_net_connect!`); `travel_to` for every clock-dependent AC (14, 51); `json_schemer` validates every API response against `docs/openapi.yaml`; system tests (Capybara + Selenium headless Chrome + axe-core-capybara) guarded by `BrowserAvailability`. Section 8.

### ADR-13 i18n: German only, still through I18n
`config.i18n.default_locale = :de`, `available_locales = [:de]`, `fallbacks` off, `raise_on_missing_translations = true` in dev/test. All view/controller/mailer/error strings in `config/locales/de/*.yml` (split: `ui`, `errors`, `grammar_terms`, `notes`), `rails-i18n` for framework strings. Rule cards and exercises are data, German by construction. AC-27 is tested by (1) `i18n-tasks` (no missing/unused keys, no hard-coded literal in views via a grep test), (2) rendering every HTML route and scanning visible text against an English-word denylist/allowlist of proper names.

### ADR-14 Hotwire Native readiness
No new backend is needed. Rules: (1) all pages work in a plain webview (no `window.open`, no hover-only UI, no browser-only dialogs; `<dialog>` is fine); (2) layout checks `turbo_native_app?` to drop header/footer chrome; (3) the cookie auth is the same as the browser (webview keeps `lucke_token`); (4) routes are stable and meaningful URLs (path configuration JSON served at `/configurations/ios_v1.json` and `android_v1.json` maps `/runden/*` to normal navigation, `/fehler-melden` and `/gruppen/beitreten` to modal); (5) bridge components are out of scope for v1. A fully native client uses `/api/v1` with bearer tokens and the OpenAPI file (client generation with any OpenAPI 3.1 generator; unverified which generator handles 3.1 best).

### ADR-15 Grammar data as versioned YAML, rule-contexts mirrored into the DB
`data/grammar/*.yaml` is the single source (reviewed by the linguist, diffable in git). `rake grammar:sync` upserts `rule_contexts` by `code` (never deletes; missing codes become `active = false`), idempotent, runs at every deploy. Rule cards and paradigms are loaded in memory at boot (frozen); `Grammar::Registry` reloads in development. Exercises reference RC rows by id; the facet-to-RC decision table (`docs/data-formats.md` section 1) makes tags verifiable.

---

## 3. System

### 3.1 Components

```mermaid
flowchart LR
  subgraph Clients
    B["Browser: Hotwire + PWA"]
    N["Native app / Hotwire Native webview"]
  end
  subgraph Rails["Rails 8.1 monolith: Puma + Solid Queue (one process)"]
    HC["HTML controllers + Turbo views"]
    AC["API v1 controllers"]
    PR["Presenters"]
    SV["Services (app/services): Learning, Content, Accounts, Leaderboards, Groups, Reports"]
    CORE["Pure core (lib/): Grammar::Inflector, Content::AnswerChecker, Learning::Mastery"]
    JOBS["Jobs: TopUp, maintenance, rebuild"]
  end
  DB[("SQLite dev/test, Postgres prod")]
  DATA[["data/grammar/*.yaml"]]
  LLM(["Claude API"])
  B --> HC
  N --> AC
  N -. webview .-> HC
  HC --> SV
  AC --> SV
  SV --> PR
  SV --> CORE
  SV --> DB
  JOBS --> SV
  JOBS --> LLM
  CORE --> DATA
```

### 3.2 Answering an exercise (the hot path)

```mermaid
sequenceDiagram
  participant U as Browser
  participant C as AnswersController
  participant S as Learning::Session.submit
  participant K as AnswerChecker + Inflector
  participant D as Database
  U->>C: POST /runden/:id/antworten (item, answer, client_attempt_id)
  C->>S: submit(user, item, answer, client_attempt_id)
  S->>D: lock session_item, find attempt by client_attempt_id (replay?)
  S->>K: check(answer, exercise.answers, exercise.token_info)
  K-->>S: verdict, token diff, per-slot outcomes
  S->>D: insert attempt + attempt_rule_contexts, upsert masteries, insert points_event(+topics), update counters (one transaction)
  S->>S: FeedbackNote (template), rule card refs, progress
  S-->>C: Feedback result
  C-->>U: Turbo Stream update #feedback (aria-live) + filled sentence, Weiter focused
```

### 3.3 Serving the next exercise

`Learning::Session.next_item` (HTML: `GET /runden/:id/uebung`, API: `POST /sessions/:id/next_item`) -> if an unanswered item exists return it -> else `Learning::Selector.pick(user, slot_kind, session)` (target RC by slot kind, then exercise by hard filters + soft score) -> insert `session_items` row with a persisted `chip_order` (`Content::ChipScrambler`, seeded by item id, guaranteed != answer order when 2+ chips, AC-1) -> if the supply fallback was used, `TopUpJob.perform_later(rc_code)`. Server time budget: 3 to 6 indexed queries, p95 < 300 ms (A-8, AC-24); `exercise_served` log line carries `duration_ms`.

---

## 4. Directory layout and module boundaries

Repo root = Rails root (repo `lucke`). Items marked (lib) are pure Ruby (no ActiveRecord).

```
.ruby-version  Gemfile  Gemfile.lock  config.ru  Rakefile  Procfile.dev
Dockerfile  .dockerignore  docker-compose.yml  fly.toml  render.yaml
bin/            setup dev rails jobs thrust docker-entrypoint
config/
  application.rb  routes.rb  database.yml  puma.rb  queue.yml  recurring.yml  importmap.rb
  learning.yml            # mastery/selector/placement parameters
  content.yml             # similarity thresholds, batch sizes, low-water mark, validator switches

  initializers/{rack_attack,lograge,content_security_policy,filter_parameter_logging,grammar}.rb
  locales/de/{ui,errors,grammar_terms,notes}.yml
data/grammar/             # taxonomy.yaml paradigms.yaml lexicon.yaml topics.yaml frames.yaml number_cues.yaml seed_sentences.yaml blocklist_de.txt
                          # rulecards/*.yml  a1_allowed_words.txt grammar_glossary.txt sem_classes.txt
db/migrate/  db/schema.rb  db/seeds.rb
docs/                     # this documentation; openapi.yaml is served by the API
lib/
  grammar/                (lib) data.rb registry.rb taxonomy.rb paradigms.rb lexicon.rb topics.rb frames.rb
                          rule_cards.rb seed_sentences.rb inflector.rb facets.rb gap_spec.rb known_forms.rb errors.rb
  content/                (lib) answer_checker.rb text_normalizer.rb diagnosis.rb chip_scrambler.rb tier.rb number_cue.rb
                          similarity.rb spec.rb candidate.rb
  learning/               (lib) mastery.rb scheduler.rb points.rb plan.rb placement_math.rb
  tasks/                  grammar.rake pool.rake admin.rake
app/
  controllers/
    application_controller.rb  concerns/{authentication,authorization,rate_limit_headers,turbo_native}.rb
    home_controller.rb rounds_controller.rb answers_controller.rb reports_controller.rb recaps_controller.rb
    rule_cards_controller.rb strengths_controller.rb leaderboards_controller.rb accounts_controller.rb merges_controller.rb
    groups_controller.rb group_memberships_controller.rb group_invites_controller.rb
    registrations_controller.rb logins_controller.rb password_resets_controller.rb pages_controller.rb errors_controller.rb
    configurations_controller.rb
    admin/{reports,exercises,pool,generation_runs}_controller.rb
    api/v1/base_controller.rb auth_controller.rb me_controller.rb sessions_controller.rb items_controller.rb
           topics_controller.rb rule_cards_controller.rb leaderboards_controller.rb groups_controller.rb
           health_controller.rb openapi_controller.rb admin/*.rb
  models/                 user identity auth_token rule_context exercise exercise_rule_context attempt
                          attempt_rule_context user_mastery learning_session session_item points_event
                          points_event_topic friend_group group_membership error_report generation_run user_merge
  services/
    accounts/             guest_bootstrap signup login logout merge_guest password_reset display_name erase token_issuer
    authentication/       resolver (bearer|cookie -> user) current
    content/              generators/{base,claude,mock}.rb generators/claude/{client,prompt,schema}.rb
                          validators/{pipeline,schema,answer_key,ambiguity,lexicon_level,cliche,profanity,dedup,frame_quota,second_pass}.rb
                          pool.rb top_up.rb budget.rb seed_loader.rb feedback_note.rb spec_planner.rb
    learning/             session.rb selector.rb placement.rb mastery_store.rb mastery_rebuilder.rb
                          points_awarder.rb progress_summary.rb mastery_map.rb recap_builder.rb variety.rb
    leaderboards/         query.rb period.rb ranker.rb cache.rb
    groups/               create.rb join.rb leave.rb
    reports/              create.rb review.rb queue.rb
    health.rb
  presenters/             exercise item feedback recap session user leaderboard group rule_card mastery_map admin_exercise
  jobs/                   content/{top_up_job,top_up_scan_job}.rb learning/rebuild_mastery_job.rb maintenance/*.rb
  mailers/                password_reset_mailer.rb
  views/                  layouts/application  home rounds answers reports recaps rule_cards strengths
                          leaderboards accounts merges groups registrations logins pwa/ pages/ admin/ shared/
  javascript/             application.js controllers/{focus,enter_guard,copy,share,install,theme}_controller.js   # per docs/03-ux.md section 12
  assets/stylesheets/     tokens.css base.css exercise.css ... (plain CSS, design tokens from 03-ux)
public/icons/  (192, 512, maskable-512, apple-touch)
test/
  fixtures/  lib/ models/ services/ controllers/ integration/ api/ system/ support/
  support/{openapi_helper,api_parity.yml,browser_availability,pool_builder,clock,llm_stubs}.rb
```

### 4.1 Module contracts (public interface; engineers implement these signatures)

**Grammar (lib/grammar)**

| Module | Responsibility | Public interface |
|---|---|---|
| `Grammar::Data` | Locate/read YAML safely (`YAML.safe_load_file(path, aliases: true)`), schema errors with file and record id | `Grammar::Data.load(name) -> Hash`, raises `Grammar::DataError` (all errors collected) |
| `Grammar::Taxonomy` | Topics, rules, rule-contexts, decision table | `#rc(code)`, `#rcs`, `#topic(id)`, `#classify(facet) -> RC`, `#children(code)`, `#parent(code)`, `#prerequisites(code)`, `#frontier_candidates(...)` is in the DB-side selector |
| `Grammar::Paradigms` | Tables | `#article(det_type, case, gn)`, `#adj_ending(decl, case, gn)`, `#pronoun(type, key, case)`, `#adjective_decl_after(det_type)` |
| `Grammar::Lexicon` | Nouns/adjectives/verbs/preps/function words | `#noun(id)`, `#adjective(lemma)`, `#verb(id)`, `#prep(id)`, `#nouns_by(domain:, sem:, cefr_max:)`, `#function_word?(w)` |
| `Grammar::Topics` | Content domains, registers, bans | `#domains`, `#domain(id)`, `#cliche?(lemma)`, `#banned_frame?(sentence)`, `#blocked_term?(sentence)`, `#vocab_ceiling(cefr)` |
| `Grammar::Frames`, `Grammar::SeedSentences`, `Grammar::RuleCards` | Loaders | `#find(id)`, `#for_rc(code)`, `RuleCards#variant_for(card_id, cefr)`, `RuleCards#error_patterns(card_id)` |
| `Grammar::GapSpec` | Value object for a gap (`type np|pron`, case, number, det, adj, noun, pron attrs) with validation | `GapSpec.parse(hash)`, `#to_h` |
| `Grammar::Inflector` | **Source of truth for answers**, facets and analysis | `#inflect(gap_spec) -> Inflected{tokens[], variants[], chips[], facets[], trap}`; `tokens[i] = {role, lemma, forms[], stem_len_fold, facets[]}`; `#analyze(string, hint_lemma: nil) -> [Analysis{lemma, facets[]}]`; `#known_form?(string) -> bool` (reverse index of every form of every lexicon/paradigm entry plus `function_words`, folded); `#rc_codes(gap_spec) -> {codes[], by_token{}}` |

**Content**

| Module | Where | Interface |
|---|---|---|
| `Content::TextNormalizer` (lib) | NFC, trim, collapse spaces, strip enclosing punctuation `.,;:!?„“"'()`, `fold` (downcase + ä->ae, ö->oe, ü->ue, ß->ss) | `normalize(str)`, `fold(str)`, `tokens(str)` |
| `Content::AnswerChecker` (lib) | Grade | `AnswerChecker.new(inflector).check(typed:, variants:, token_info:) -> Verdict{result :correct/:correct_typo/:incorrect, matched_variant, token_diff[], hint, normalized}`; rules in section 6.1 |
| `Content::Diagnosis` (lib) | Which slots/facets were wrong | `Diagnosis.call(verdict, exercise_token_info, inflector) -> {slot_outcomes[{slot, correct, weight}], errors[{slot, given, expected, given_facets, expected_facets, kind}]}` |
| `Content::ChipScrambler` (lib) | | `scramble(chips, seed:, answer_order:) -> Array` (never equals answer order if 2+ distinct chips) |
| `Content::Tier` (lib) | A-19 | `Tier.compute(chip_count:, trap:, frame_cefr:) -> 1..5` |
| `Content::Similarity` (lib) | | `jaccard(a, b)`, `dice_trigrams(a, b)`, `near_duplicate?(a, b, thresholds)` |
| `Content::Spec` (lib) | Value object: `rc_codes[]`, `primary_rc`, `cefr`, `domain`, `register`, `frame_id?`, `gap_shape`, `lexical:{noun_ids?, adjectives?, max_cefr, gap_extra_levels, banned_lemmas[]}`, `count`, `seed` | `Spec.new(...)`, `#to_h`, `#digest` |
| `Content::Candidate` (lib) | Generator output before validation | `{sentence_before, sentence_after, gap(hash), claimed_answers[], trigger{kind,id,text_de}, lemmas[], frame_id?, claimed_rc_codes[], source_meta{}}` |
| `Content::Generators::Base` | Interface | `generate(spec) -> GenerationResult{candidates[], usage{input_tokens,output_tokens}, cost_micros, raw_ref}` |
| `Content::Generators::Claude` | LLM generator | builds prompt from spec + lexicon excerpt + frame hints + recent sentences to avoid; forced tool call `submit_sentences`; maps tool input to `Candidate`s |
| `Content::Generators::Mock` | Offline, deterministic (`Random.new(spec.seed)`): frame x lexicon enumeration with `sem` compatibility, shapes whose facets include the target RC | same interface; zero network; cost 0 |
| `Content::Validators::*` | One check each, `call(candidate, ctx) -> Result{ok, reason, details}`; `Pipeline.run(candidate, ctx) -> Report{ok, results[], derived{answers, chips, rc_codes, tier, head_lemma, trap}}` | order: `Schema`, `FrameConformance`, `LexiconLevel`, `Cliche`, `Profanity`, `AnswerKey`, `Ambiguity`, `Dedup`, `FrameQuota`, `SecondPass` (last: costs money; skipped for mock/seed, recorded `unverified`) |
| `Content::Pool` | DB | `insert!(candidate, report, run:)`, `servable(rc:, user:, filters)` scope, `supply(rc, user)`, `flag!`, `reactivate!`, `retire!`, `stats` |
| `Content::TopUp` | Planner + executor | `plan(now) -> [Spec]` (low-water per RC for active learners, demand from weak/due masteries), `run(specs, provider:) -> [GenerationRun]` |
| `Content::Budget` | | `remaining(day)`, `reserve!(estimate)`, `settle!(run, usage)`, `exhausted?` |
| `Content::SeedLoader` | | `load!(path) -> {created, updated, unchanged}`; verifies each seed with the Inflector (AC-10) |
| `Content::FeedbackNote` | German note | `call(verdict:, diagnosis:, exercise:, rc_cards:, learner_level:) -> Note{text, source, error_pattern}` (template; optional LLM polish) |

**Learning**

| Module | Where | Interface |
|---|---|---|
| `Learning::Mastery` (lib) | Evidence + decay maths | `State = Data.define(:succ, :fail, :n, :stability, :last_seen_at, :due_at, :recent, :tier, :consecutive_correct)`; `update(state, correct:, weight:, at:, params:) -> State`; `p_hat(state, prior:, params:)`; `effective(state, prior:, at:, params:) -> 0..1`; `classify(m) -> :weak/:mid/:good/:secure`; replay-safe (pure fold) |
| `Learning::Scheduler` (lib) | | `due_at(state, params)`, `due?(state, at)`, `priority(state, m, at)` |
| `Learning::Points` (lib) | | `Points.for(correct:, cefr_band:) -> 0/1/2/3`; `Points.band(cefr)` (A1, A2 -> 1; B1, B2 -> 2; C1 -> 3) |
| `Learning::Plan` (lib) | Slot composition | `Plan.build(counts_available:, placement:, size: 10, params) -> ["drill", ...]` |
| `Learning::Selector` | DB | `pick(user:, session:, slot_kind:, position:) -> Pick{rc, exercise, tier, fallback}`; contains `Variety` rules |
| `Learning::Placement` | DB + math | `target_for(user, history)`, `estimate(user_masteries) -> {level, confidence}`, `done?(user)` |
| `Learning::Session` | DB | `start(user, abandon_current:)`, `current(user)`, `next_item(session)`, `submit(item:, answer:, client_attempt_id:, time_ms:)`, `recap(session)`, `abandon(session)` |
| `Learning::MasteryStore` | DB | `load(user)`, `apply_attempt!(user, attempt, outcomes)`, `Learning::MasteryRebuilder.call(user, rc_ids:)` replays attempts chronologically |

**Others**: `Leaderboards::Query.call(user:, scope:, period:, topic:, group:, limit:) -> Board`, `Leaderboards::Period.week_key(time)` / `.current`, `Leaderboards::Ranker.rank(rows)`; `Accounts::*`, `Groups::*`, `Reports::*` as in `docs/api-contract.md` section 1.

**Rules of the road.** Controllers never touch models for writes except through services; services never render; presenters never query; `lib/` never touches the DB; every time-dependent method takes `at:` or uses `Time.current` (never `Time.now`) so `travel_to` works; no `default_scope`; no callbacks that write other tables (explicit services instead).

---

## 5. Data model

Conventions: PK `id bigint`; `public_id string` (prefixed, unique) wherever an id leaves the server; `created_at`/`updated_at datetime(6)` on every table unless noted; all FKs have indexes and `foreign_key: true` (SQLite enforces them in Rails); `string` columns have explicit `limit` in Rails (PG does not enforce lengths otherwise, so model validations repeat limits); enums are `string` columns with `check_constraint`s and Rails `enum` declarations.

### 5.1 ER diagram

```mermaid
erDiagram
  USERS ||--o{ AUTH_TOKENS : "has"
  USERS ||--o| IDENTITIES : "password login"
  USERS ||--o{ LEARNING_SESSIONS : "plays"
  USERS ||--o{ ATTEMPTS : "makes"
  USERS ||--o{ USER_MASTERIES : "has"
  USERS ||--o{ POINTS_EVENTS : "earns"
  USERS ||--o{ GROUP_MEMBERSHIPS : "joins"
  USERS ||--o{ ERROR_REPORTS : "files"
  USERS ||--o| USER_MERGES : "merged as source"
  FRIEND_GROUPS ||--o{ GROUP_MEMBERSHIPS : "has"
  LEARNING_SESSIONS ||--o{ SESSION_ITEMS : "contains"
  EXERCISES ||--o{ SESSION_ITEMS : "served as"
  SESSION_ITEMS ||--o| ATTEMPTS : "answered by"
  EXERCISES ||--o{ ATTEMPTS : "graded"
  EXERCISES ||--o{ EXERCISE_RULE_CONTEXTS : "tagged"
  RULE_CONTEXTS ||--o{ EXERCISE_RULE_CONTEXTS : "tags"
  RULE_CONTEXTS ||--o{ USER_MASTERIES : "tracked in"
  ATTEMPTS ||--o{ ATTEMPT_RULE_CONTEXTS : "outcome per RC"
  RULE_CONTEXTS ||--o{ ATTEMPT_RULE_CONTEXTS : "scored"
  ATTEMPTS ||--o| POINTS_EVENTS : "awards"
  POINTS_EVENTS ||--o{ POINTS_EVENT_TOPICS : "counts toward"
  EXERCISES ||--o{ ERROR_REPORTS : "reported"
  GENERATION_RUNS ||--o{ EXERCISES : "produced"
  RULE_CONTEXTS ||--o{ GENERATION_RUNS : "targeted"

  USERS {
    bigint id PK
    string public_id UK
    string kind "guest|registered"
    string role "user|admin"
    string display_name
    string display_name_key UK
    string level_estimate
    int points_total
    bigint merged_into_id FK
  }
  AUTH_TOKENS {
    bigint id PK
    bigint user_id FK
    string token_digest UK
    string purpose "guest|session"
    datetime expires_at
    datetime revoked_at
  }
  IDENTITIES {
    bigint id PK
    bigint user_id FK
    string provider
    string uid UK
    string password_digest
  }
  RULE_CONTEXTS {
    bigint id PK
    string code UK
    string rule_code
    string grammar_topic
    string cefr
    int points_band
    float difficulty_weight
    string parent_code
    json prerequisites
    json attrs
  }
  EXERCISES {
    bigint id PK
    string public_id UK
    string status
    string source
    string frame_id
    string head_lemma
    string cefr
    int tier
    json chips
    json answers
    json gap
    json spec
    json validator_results
    bigint primary_rule_context_id FK
    bigint generation_run_id FK
  }
  EXERCISE_RULE_CONTEXTS {
    bigint id PK
    bigint exercise_id FK
    bigint rule_context_id FK
    string role "primary|secondary"
    json slots
  }
  LEARNING_SESSIONS {
    bigint id PK
    string public_id UK
    bigint user_id FK
    string status
    json plan
    json recap
  }
  SESSION_ITEMS {
    bigint id PK
    string public_id UK
    bigint learning_session_id FK
    bigint user_id FK
    bigint exercise_id FK
    bigint rule_context_id FK
    int position
    string slot_kind
    json chip_order
    string status
  }
  ATTEMPTS {
    bigint id PK
    string public_id UK
    bigint user_id FK
    bigint session_item_id FK
    bigint exercise_id FK
    string client_attempt_id
    string verdict
    boolean correct
    boolean counts_for_mastery
    datetime answered_at
  }
  ATTEMPT_RULE_CONTEXTS {
    bigint id PK
    bigint attempt_id FK
    bigint rule_context_id FK
    boolean correct
    float weight
  }
  USER_MASTERIES {
    bigint id PK
    bigint user_id FK
    bigint rule_context_id FK
    float evidence_succ
    float evidence_fail
    float stability_days
    datetime last_seen_at
    datetime due_at
    int current_tier
  }
  POINTS_EVENTS {
    bigint id PK
    bigint user_id FK
    bigint attempt_id FK
    int points
    string week_key
    datetime occurred_at
  }
  POINTS_EVENT_TOPICS {
    bigint id PK
    bigint points_event_id FK
    bigint user_id FK
    string grammar_topic
    string week_key
    int points
  }
  FRIEND_GROUPS {
    bigint id PK
    string public_id UK
    string name
    string invite_code UK
    bigint owner_id FK
  }
  GROUP_MEMBERSHIPS {
    bigint id PK
    bigint friend_group_id FK
    bigint user_id FK
    string role
  }
  ERROR_REPORTS {
    bigint id PK
    string public_id UK
    bigint exercise_id FK
    bigint user_id FK
    string category
    string status
    string resolution
  }
  GENERATION_RUNS {
    bigint id PK
    string provider
    string model
    bigint rule_context_id FK
    string status
    bigint cost_micros
    date budget_day
  }
  USER_MERGES {
    bigint id PK
    bigint source_user_id FK
    bigint target_user_id FK
    json stats
  }
```

### 5.2 Tables

Types: s = string(limit), t = text, i = integer, b = bigint, f = float, bool, dt = datetime(6), d = date, j = json.

**users**

| Column | Type | Constraints / notes |
|---|---|---|
| id | b PK | |
| public_id | s(24) | NOT NULL, unique |
| kind | s(12) | NOT NULL default `guest`; check in (`guest`,`registered`) |
| role | s(8) | NOT NULL default `user`; check in (`user`,`admin`); admin requires `kind = registered` (model validation) |
| display_name | s(20) | NULL; 2 to 20 chars |
| display_name_key | s(40) | NULL; NFKC + downcase + fold; **unique where not null** (partial index) |
| level_estimate | s(2) | NULL or A1..C1 (check) |
| level_score | f | NOT NULL default 0 (internal continuous estimate 0..5) |
| placement_completed_at | dt | NULL (set when `attempts_count >= 20`) |
| attempts_count / correct_count / points_total | i | NOT NULL default 0 (counter caches, updated in the answer transaction; check >= 0) |
| merged_into_id | b FK users | NULL; set on a retired guest |
| registered_at | dt | NULL |
| last_seen_at | dt | updated at most once per 10 min |
| locale | s(5) | default `de` (reserved) |
| name_locked | bool | NOT NULL default false; set by an admin: the user cannot change `display_name` and the name is shown as is |
| name_reports_count | i | NOT NULL default 0 |
| Indexes | | `public_id` unique; `display_name_key` unique partial; `(kind, last_seen_at)`; `merged_into_id`; `(points_total)` partial where `display_name IS NOT NULL` (all-time global board) |

**identities** (future OAuth providers fit without touching users)

| Column | Type | Notes |
|---|---|---|
| user_id | b FK | NOT NULL |
| provider | s(16) | NOT NULL (`password`) |
| uid | s(254) | NOT NULL: normalised email for `password` |
| email | s(254) | as typed (display, mailer) |
| password_digest | s(255) | bcrypt; NULL for non-password providers |
| verified_at | dt | NULL (email verification not in v1) |
| last_login_at | dt | |
| Indexes | | unique `(provider, uid)`; unique `(user_id, provider)` |

**auth_tokens**

| Column | Type | Notes |
|---|---|---|
| user_id | b FK | NOT NULL |
| token_digest | s(64) | NOT NULL unique; SHA-256 hex of the raw token (raw token has 256 bits of entropy, so no slow hash needed) |
| purpose | s(8) | `guest` or `session` (check) |
| client | s(16) | `web`, `api`, `native` (informational) |
| user_agent | s(255) | truncated |
| last_used_at | dt | sliding expiry refreshed at most once per day |
| expires_at | dt | NOT NULL |
| revoked_at | dt | NULL |
| Indexes | | `token_digest` unique; `(user_id, revoked_at)`; `expires_at` |

**rule_contexts** (synced from `taxonomy.yaml`; never deleted)

| Column | Type | Notes |
|---|---|---|
| code | s(64) | NOT NULL unique, e.g. `ART.DAT.M.DEF` |
| rule_code | s(64) | NOT NULL |
| grammar_topic | s(32) | NOT NULL (board topic id, e.g. `dativ`) |
| cefr | s(2) | NOT NULL check A1..C1 |
| difficulty_weight | f | NOT NULL default 1.0 |
| points_band | i | NOT NULL 1..3 (derived from cefr: A1, A2 -> 1; B1, B2 -> 2; C1 -> 3) |
| title_de | s(120) | |
| parent_code | s(64) | NULL; rule id or RC code (back-off) |
| prerequisites | j | array of RC codes |
| attrs | j | facet pattern |
| position | i | taxonomy order |
| rulecard_id | s(64) | |
| active | bool | NOT NULL default true |
| taxonomy_version | s(32) | content hash of the file at last sync |
| Indexes | | `code` unique; `grammar_topic`; `(cefr, position)`; `rule_code` |

**exercises** (the pool)

| Column | Type | Notes |
|---|---|---|
| public_id | s(24) | unique |
| status | s(10) | NOT NULL default `candidate`; check in (`candidate`,`active`,`flagged`,`retired`,`rejected`) |
| source | s(8) | `seed`,`mock`,`claude`,`manual` |
| source_ref | s(80) | seed id; **unique `(source, source_ref)` where source_ref NOT NULL** |
| frame_id | s(80) | NOT NULL (variety windows) |
| sentence_before / sentence_after | t | NOT NULL (the gap sits between; `sentence_after` may be `""`) |
| chips | j | NOT NULL: base-form chip strings **in answer order**; scrambling happens per served item |
| gap | j | NOT NULL: the `GapSpec` hash |
| answers | j | NOT NULL: all valid full-gap strings; first = canonical (derived by the Inflector) |
| token_info | j | NOT NULL: per answer token `{role, lemma, stem_len_fold, facets}` for the checker and diagnosis |
| head_lemma | s(80) | the noun (or pronoun) lemma of the gap (variety) |
| lemmas | j | all lexicon ids in sentence + gap (dedup, windows) |
| domain | s(40) | |
| register | s(10) | check in informal, neutral, formal |
| cefr | s(2) | NOT NULL |
| tier | i | NOT NULL check 1..5 (A-19) |
| trap | bool | NOT NULL default false (distractorFlag) |
| trigger_key | s(80) | e.g. `verb:geben` |
| trigger_text_de | s(200) | for notes (`{trigger_de}`) |
| primary_rule_context_id | b FK | NOT NULL |
| points_band | i | copy of the primary RC's band (immutable per exercise) |
| normalized_digest | s(64) | NOT NULL, **unique**: SHA-256 of `fold(sentence_before + answers[0] + sentence_after)` (exact duplicates anywhere in the pool) |
| spec | j | the generation spec (or seed/frame ref) |
| validator_results | j | per check `{ok, reason, details}`; `unverified` flag below |
| unverified | bool | second LLM pass skipped (mock/seed/no key) |
| generation_run_id | b FK | NULL |
| served_count / answered_count / correct_count / reports_count | i | counters (served incremented on bind) |
| activated_at / flagged_at / retired_at | dt | |
| content_version | i | default 1; bumped when a seed is re-imported with changes |
| Indexes | | `public_id` unique; `(status, primary_rule_context_id, cefr, tier)` (main pool query); `(source, source_ref)` unique partial; `normalized_digest` unique; `frame_id`; `head_lemma`; `domain`; `generation_run_id` |

**exercise_rule_contexts**

| Column | Type | Notes |
|---|---|---|
| exercise_id, rule_context_id | b FK | NOT NULL, **unique together** |
| role | s(9) | `primary` or `secondary`; exactly one primary per exercise (**unique partial index on `exercise_id` where role = 'primary'**) |
| slots | j | answer-token indexes this RC covers (attribution) |
| Indexes | | `(rule_context_id, exercise_id)`, `exercise_id` |

**learning_sessions** (AR class `LearningSession`; the service module is `Learning::Session`)

| Column | Type | Notes |
|---|---|---|
| public_id | s(24) | unique |
| user_id | b FK | NOT NULL |
| status | s(11) | `in_progress`,`completed`,`abandoned` (check) |
| size | i | NOT NULL default 10 |
| placement | bool | NOT NULL default false |
| plan | j | slot kinds, e.g. `["drill","drill","frontier",...]` |
| answered_count / correct_count / points_earned | i | NOT NULL default 0 |
| recap | j | frozen at completion |
| started_at / last_activity_at / completed_at / abandoned_at | dt | |
| Indexes | | **unique `(user_id)` where status = 'in_progress'** (one open session); `(user_id, started_at)`; `(status, last_activity_at)` for the expiry job |

**session_items**

| Column | Type | Notes |
|---|---|---|
| public_id | s(24) | unique |
| learning_session_id, user_id, exercise_id, rule_context_id | b FK | NOT NULL (`rule_context_id` = slot's target RC) |
| position | i | 1..size |
| slot_kind | s(10) | `drill`,`frontier`,`review`,`placement` |
| target_tier | i | |
| chip_order | j | scrambled chips as served (stable across reloads) |
| status | s(8) | `served`,`answered`,`replaced` |
| served_at / answered_at | dt | |
| replaced_reason | s(20) | `reported` (an unanswered item was swapped after the reporter flagged it) |
| Indexes | | **unique `(learning_session_id, position)` where status <> 'replaced'**; `(user_id, served_at)`; `(user_id, exercise_id)`; `exercise_id` |

**attempts**

| Column | Type | Notes |
|---|---|---|
| public_id | s(24) | unique |
| user_id, exercise_id | b FK | NOT NULL |
| session_item_id | b FK | NOT NULL, **unique** (one attempt per served item) |
| client_attempt_id | s(36) | NOT NULL; **unique `(user_id, client_attempt_id)`** (AC-49) |
| raw_answer | s(200) | as typed (truncated to 200) |
| normalized_answer | s(200) | |
| verdict | s(22) | `correct`,`correct_typo`,`correct_transliterated`,`incorrect` |
| correct | bool | NOT NULL |
| matched_variant | s(200) | |
| diagnosis | j | error list, patterns |
| feedback | j | stored response for idempotent replay and recap |
| time_ms | i | clamped 0..3,600,000 |
| counts_for_mastery | bool | NOT NULL default true |
| excluded_reason | s(20) | `retired` only (set when an admin rejects the sentence; **never set by a user report**) |
| answered_at | dt | NOT NULL |
| Indexes | | `(user_id, answered_at)`; `exercise_id`; the uniques above |

**attempt_rule_contexts**: `attempt_id`, `rule_context_id` (unique together), `correct bool`, `weight float default 1.0`; index `rule_context_id`.

**masteries** (AR class `UserMastery`, `self.table_name = "masteries"`)

| Column | Type | Notes |
|---|---|---|
| user_id, rule_context_id | b FK | **unique together** |
| evidence_succ / evidence_fail | f | NOT NULL default 0; decayed pseudo-counts |
| n_attempts / n_correct | i | |
| recent_results | s(8) | last up to 5 outcomes as `1`/`0` string (AC-18 window) |
| consecutive_correct | i | internal only (never shown; AC-57 forbids streak UI) |
| stability_days | f | NOT NULL default 1.0 |
| last_seen_at / due_at | dt | |
| current_tier | i | 1..5 default 1 |
| Indexes | | `(user_id, due_at)`; `(user_id, last_seen_at)` |

**points_events**: `user_id` FK, `attempt_id` FK **unique** (AC-49), `points i >= 0`, `base_points i >= 0` (band points before the ß bonus), `band i`, `week_key s(8)` ("2026-W42", Europe/Berlin ISO week-year), `occurred_at dt`. Indexes: `(week_key, user_id)`, `(user_id, occurred_at)`.
**points_event_topics**: `points_event_id` FK, `user_id` FK, `grammar_topic s(32)`, `week_key s(8)`, `points i`, `occurred_at dt`; unique `(points_event_id, grammar_topic)`; indexes `(grammar_topic, week_key, user_id)`, `(grammar_topic, user_id)`.

**friend_groups**: `public_id` unique, `name s(40)`, `invite_code s(10)` unique (Crockford base32 alphabet `0123456789ABCDEFGHJKMNPQRSTVWXYZ`, 8 chars), `invite_expires_at dt` (30 days after creation or last rotation; expired codes answer `invalid_invite_code`), `owner_id` FK users, `archived_at`. **group_memberships**: `friend_group_id`, `user_id` (unique together), `role` (`owner`,`member`), `joined_at`; index `user_id`. Limits (model validations): 50 members per group, 10 groups per user.

**error_reports** (rev 2): `public_id` unique, `kind` (`sentence`,`name`), `exercise_id` FK null (sentence reports), `reported_user_id` FK users null (name reports), `user_id` FK (reporter), `session_item_id` FK null, `category` (`wrong_answer`,`unnatural`,`ambiguous`,`other`; for names: `inappropriate`,`impersonation`,`other`), `note t` (<= 500), `status` (`open`,`resolved`), `resolution` (`sentence_approved`,`sentence_rejected`,`name_ok`,`name_renamed`,`name_locked`), `counted bool default true` (false when the reporter was over the daily exclusion cap), `reporter_kind` (`guest`,`registered`, snapshot), `times_reported i default 1`, `reviewed_by_id` FK users null, `reviewed_at`, `review_note t`; **unique `(kind, exercise_id, user_id)` and unique `(kind, reported_user_id, user_id)`** (merge repeats, AC-61); indexes `(status, created_at)`, `exercise_id`, `reported_user_id`, `(user_id, created_at)`.

**generation_runs**: `provider` (`claude`,`mock`), `model s(64)`, `rule_context_id` FK null, `kind` (`topup`,`manual`,`seed_fill`), `spec j`, `status` (`running`,`succeeded`,`failed`,`skipped_budget`), `requested/generated/accepted/rejected i`, `rejection_reasons j` (counts per reason, plus first 20 samples), `input_tokens/output_tokens i`, `cost_micros b` (millionths of USD; running rows hold the reserved estimate), `budget_day d` (Europe/Berlin), `error s(500)`, `started_at/finished_at dt`; indexes `(budget_day, status)`, `rule_context_id`.

**user_merges**: `source_user_id` FK **unique**, `target_user_id` FK, `stats j`, `merged_at dt`. (Idempotency record; summary for repeated calls.)

Solid Queue tables (`solid_queue_*`) come from the gem's schema, installed as a normal migration.

**Fixtures** cover users (guest, registered, admin), 12 RCs, 40 exercises, masteries, a completed and an open session, a group. Pool-heavy tests (variety, simulation) build pools with `Content::Generators::Mock` in `setup` (deterministic seed), not with fixtures.

### 5.3 Leaderboard "views"

Not DB views (portable and testable in Ruby/AR). `Leaderboards::Query` builds:
- **global all-time**: `users WHERE display_name IS NOT NULL AND points_total > 0 ORDER BY points_total DESC, <achieved_at> ASC, id ASC LIMIT n`, where `achieved_at` = `MAX(points_events.occurred_at)` per user via a grouped join only on the top-n candidate ids (two-step: candidates by points, then fetch `MAX(occurred_at)` for the ids and re-sort ties in Ruby);
- **global weekly**: `SELECT user_id, SUM(points) p, MAX(occurred_at) a FROM points_events WHERE week_key = ? GROUP BY user_id` joined to named users, order `p DESC, a ASC, user_id ASC`, limit n;
- **topic weekly/all**: same on `points_event_topics WHERE grammar_topic = ? [AND week_key = ?]`;
- **group**: same as global but `user_id IN (member ids)` (a group board counts all of a member's points in the period, independent of the join date);
- **my rank**: `1 + COUNT(users with higher points)` plus ties handled by competition ranking (rank = 1 + number of users with strictly more points); my row is returned in `me` even when outside the top.
Cache key `lb:{scope}:{topic|group}:{period}:{week_key}:{limit}`, TTL `LEADERBOARD_CACHE_TTL` (30 s); `me` is never cached. A test compares the Ruby ranker with brute force on random data. If boards outgrow aggregates, add a nightly materialised `leaderboard_totals` table; not needed for v1.

---

## 6. Core algorithms

### 6.1 Answer checking (AC-1 to AC-9, AC-63, AC-64)

Inputs: typed string, the exercise's `answers` (variants, each a space-separated token sequence) and `token_info` (per answer token: `lemma`, `stem_len_fold`, `facets`).

**Normalisation (applied to typed input and, for comparison, to expected tokens).**
1. Unicode NFC; trim; collapse internal whitespace (including NBSP and tabs) to single spaces.
2. Strip leading/trailing punctuation from the whole string and from each token: `. , ; : ! ? „ “ " ' ( )`. Inner hyphens/apostrophes stay.
3. Blank after this step -> `422 empty_answer`, **no attempt**, no mastery, no points (AC-9).
4. `fold(token)` = Unicode downcase, then `ä->ae`, `ö->oe`, `ü->ue`, `ß->ss` (applied to **both** typed and expected). Consequences: `schoenen Maeusen` == `schönen Mäusen` (AC-5); `schonen Mausen` folds to `schonen mausen` and does not equal `schoenen maeusen` (rejected); `ss` is accepted for `ß`. Capitalisation is not graded: a lowercase noun is correct with `hint.kind = capitalization` ("Nomen schreibt man groß."). Quirk accepted: a typed `ß` where `ss` is expected also passes (fold equal).

**Grading algorithm.**
```text
typed_tokens = tokens(normalize(typed))
for each variant v in answers (ordered, first preferred):
  exp_tokens = tokens(v)
  next unless exp_tokens.size == typed_tokens.size        # word count must match
  # 1) exact (folded) match -> :correct   (ties: first variant wins; report matched_variant)
  # 2) typo tolerance, only if exactly ONE token differs (folded) and ALL of:
  #      a. len(expected token, unfolded chars) >= 5                         (A-3)
  #      b. osa_distance(fold(typed_i), fold(exp_i)) == 1                    (one insert/delete/substitute/adjacent swap)
  #      c. NOT inflector.known_form?(typed_i)                                (AC-63/64: never forgive a real word)
  #      d. the single edit does not touch the inflectional suffix zone of exp_i:
  #           suffix_start = token_info[i].stem_len_fold  (length of the common folded prefix of lemma and form)
  #           suffix = exp_len_fold - suffix_start
  #           substitution/deletion/transposition at expected index j (j or j+1 for swaps): require j < suffix_start
  #           insertion before expected index p: allowed iff suffix == 0 or p < suffix_start
  #      e. the edit is NOT an umlaut/ß transliteration slip: if fold(typed_i) == fold(exp_i) was false only because of a letter pair
  #           a/ä, o/ö, u/ü, ss/ß, ae/ä, oe/ö, ue/ü, the token is incorrect (a bare a/o/u for ä/ö/ü is never a "typo")
  #      -> :correct_typo with hint "Fast richtig: schreibe „<expected>“."
  #   All other mismatches -> candidate :incorrect for this variant
return best verdict over variants: correct > correct_typo > incorrect
for :incorrect: token_diff by position when counts equal; if the multiset of typed tokens equals the expected multiset in a different order -> diff kind :order
```
Properties and why they satisfy the ACs:
- **AC-2** `dem kleinen Mann` == expected -> correct, no rule card forced.
- **AC-3** `dem kleine Mann`: `kleine` is a known form (adjective paradigm) -> (c) fails -> incorrect although distance is 1.
- **AC-4** `meine Freundinn`: expected token `Freundin` has 8 chars, lemma = form so suffix is empty, insertion at the end allowed, `Freundinn` is not a known form -> `correct_typo`. `meinen Freundin` for `meine Freundin`: `meinen` is a known form -> incorrect.
- **AC-63** `dem kleinen Man`: `Mann` has 4 chars (< 5) and `man` is in `function_words` -> incorrect.
- **AC-64 (narrowed, rev 2)** pairs `Man`/`Mann` (length and word), `Hund`/`Hunde` (`Hunde` is a known form), `den`/`dem` (length 3 and known), `kleine`/`kleinen` (known form): all rejected. The **known-form index = every form of every lexicon entry and every paradigm cell + `function_words`** (+ an optional Hunspell-derived word list if one is added later). It does **not** cover all of German: a typed real word that is in neither the lexicon nor `function_words` can be forgiven as a typo (limited by rules a, b, d, e). This limitation is accepted, recorded in assumption A-3 and covered by tests that only claim the lexicon/function-word scope.
- **Ending errors are never forgiven**: besides (c), rule (d) blocks edits inside the inflectional suffix, so `Freundinne` for `Freundinnen`, or a dropped final `-n`, cannot pass even if the typed string is not a known word. Example: expected `Kunden` (lemma `Kunde`, `stem_len_fold = 4`, suffix `n`), typed `Kunde` -> known form anyway; typed `Kundn` -> substitution inside suffix -> incorrect.
- **AC-6** variants: `des Mannes` / `des Manns` both in `answers`; `den Hund` for a dative gap matches nothing and is not typo-close (length < 5 / known).
- **ß typed as `ss` (owner decision, rev 3).** Only where the expected answer (the matched variant) contains `ß`: if the folded comparison matches but the typed token has `ss` where the expected token has `ß`, the verdict is `correct_transliterated` (`correct = true`) and the result carries `spelling_note {typed, expected}` (e.g. typed `Strassen`, expected `Straßen`; German note: "Richtig! Mit ß: Straßen."). Mastery treats it exactly like `correct` (no miss, no penalty, same `attempt_rule_contexts` outcome, tier/stability unaffected). It does **not** apply to `ae/oe/ue` for `ä/ö/ü` (verdict stays `correct`, full points, optional umlaut tip only) and not where the expected answer has no `ß` (a typed `ß` for an expected `ss` is accepted as `correct` as before, no note). `correct_typo` can combine with it (the spelling note is kept; the ß bonus rule still applies to the points). Test rows: expected `die Straßen`: typed `die Straßen` -> `correct`, normal points + bonus (`points_breakdown {base: b, bonus: 1, awarded: b+1, reason: "eszett_typed"}`); `die Strassen` -> `correct_transliterated` with `spelling_note {typed: "Strassen", expected: "Straßen"}`, normal points and **no bonus**, mastery identical to `correct`; typed `Straßen` -> `correct`, normal points **+1 bonus**; `die Strasen` -> incorrect; expected `schönen Mäusen`: `schoenen Maeusen` -> `correct` (no note, full points); expected `dass`-type `ss` word: typed `daß` -> `correct`, no note.
- **Umlaut rule (e)**: `schonen Mäusen` (bare `o` for `ö`) is rejected (AC-5). The folded comparison already accepts the transliterations `ae/oe/ue/ss`, and rule (e) stops the typo path from forgiving the missing-umlaut slip (`Mausen`). Test rows: `schonen Mäusen`, `schonen Mausen`, `schoenen Mausen`, `schönen Mäuse`, all rejected; `schoenen Maeusen` accepted.
- Max **one** forgiven token per answer; a typo plus a wrong ending elsewhere is incorrect.
- The checker is pure; the table-driven test file `test/lib/answer_checker_test.rb` contains at least 120 rows (all ACs above, plus property tests: for every seed, every single-character mutation of every token that is a known form is rejected; every mutation that is not a known form and respects (a)-(d) is accepted).
- Not supported in v1: typing the whole sentence. If the typed text equals `sentence_before + answer + sentence_after` it is treated as incorrect with the hint "Schreibe nur die Lücke." (kind `format`, no mastery penalty, no attempt counted). This is a deliberate UX guard, to be confirmed by ux.

**Outputs** feed `Content::Diagnosis`: per answer token, correct or not; `slot_outcomes` per rule-context (via `exercise_rule_contexts.slots`): an RC is *correct* if all its slots are correct. A wrong token is blamed only on RCs covering that slot. Word-count or order errors (`diff kind order/missing/extra`) cannot be attributed: all RCs of the exercise get `correct = false, weight = 0.5`. A forgiven typo counts as correct for all RCs.

### 6.2 Mastery (AC-13, AC-14, AC-17; parameters in `config/learning.yml`)

Per user x RC state (`masteries` row), updated per attempt by the pure function `Learning::Mastery.update`:
```text
succ' = γ·succ + w·[correct]          γ = 0.92 (forgetting of old evidence per attempt)
fail' = γ·fail + w·[wrong]            w = outcome weight (1.0, or 0.5 for unattributable errors)
n' = n + 1; recent' = last 5 outcomes
stability S: correct -> S' = min(S·2.0, 180); wrong -> S' = max(0.5, S·0.5)    (days; S0 = 1.0)
last_seen' = at;  due_at' = at + S'·log2(1/θ),  θ = 0.85
p̂ = (succ + k·p0) / (succ + fail + k)            k = 2 pseudo-counts, p0 = prior (below)
effective(at) = p̂ · (λ + (1−λ)·R),  R = 2^(−Δdays/S),  λ = 0.6, Δdays = at − last_seen
```
- **Prior / back-off.** `p0` = evidence-weighted mean `p̂` of the user's other RCs under the same `parent_code` (rule) if they carry >= 3 pseudo-observations in total, else the level prior (0.6 for RCs at or below the current level estimate, 0.4 above). This is what makes a learner with 2 attempts on a sparse RC get a sensible estimate.
- **AC-13**: only RCs in `attempt_rule_contexts` are touched; correct raises `p̂`, wrong lowers it.
- **AC-14**: with `Δ = 30 d` and finite `S`, `R < 1`, hence `effective` is strictly below the same-moment value at Δ = 0 for any `p̂ > 0`; `due?` becomes true once `at >= due_at`. Tested with `travel_to`.
- **Classification** (`Mastery.classify`): `weak` if `effective <= 0.35` (AC-15), `secure` if `>= 0.75` (AC-17; the selector calls this "mastered"), `mid` for (0.35, 0.55), `good` for [0.55, 0.75); no row = `new`. The API/UX meter uses `state` + `level` 0..4 (new 0, weak 1, mid 2, good 3, secure 4) and never exposes decimals to learners. "due" = `at >= due_at`.
- **Replay safety.** The state is a fold over attempts ordered by `answered_at` (ties by id) restricted to `counts_for_mastery`. `MasteryRebuilder` recomputes exactly this fold; guest merge (6.5), guest merge, admin rejection of a sentence (attempts on a sentence **rejected by an admin** are excluded) and retirement use it; *reporting a sentence never excludes the reporter's attempt* (rev 2). `masteries` is a cache of that fold, so bugs are repairable.
- **Placement estimate** `Learning::Placement.estimate`: highest level L such that, over RCs of level L attempted >= 3 times (combined), the evidence-weighted mean effective mastery is >= 0.65 **and** every lower level also reaches >= 0.6; `level_score` is the continuous interpolation; confidence = f(attempts). Stored on `users.level_estimate` after each attempt (used internally for the frontier cap and priors). **The API exposes it only once `placement_done`** (`attempts_count >= 20`, A-4, AC-12; before that `level_estimate` is `null` and the UI says "Wir finden dein Niveau beim Üben."); the estimate keeps updating afterwards.

### 6.3 Sessions, slots and selection (AC-11, AC-15 to AC-21, AC-23)

**Plan** (`Learning::Plan.build`), 10 slots per session, stored in `learning_sessions.plan`:
- Normal learners: `drill x6, frontier x3, review x1` (60/30/10, inside the A-5 bands); if no frontier RC exists, frontier slots become drill; if no mastered RC exists, the review slot becomes drill; if no weak/learning RC exists, drill slots become frontier then review. Order: shuffled with a seeded RNG but never two review/frontier in a row at the start; slot 1 of a returning learner is a drill. At most 2 review items per session; at least 1 frontier if any frontier RC exists (AC-16).
- Placement phase (`attempts_count < 20`): all slots `placement`.

**Target RC per slot** (`Selector`):
- `placement`: `Placement.target_for`: start at A1; walk up one CEFR level after 2 consecutive correct at the current level (quick ramp), stay after one miss, step down after 2 misses in the last 3; always choose an RC of a rule not used in the last 2 slots, preferring unattempted RCs (information gain). Guarantees >= 3 rules and >= 2 levels within 20 for a learner who answers correctly (AC-12), first item always A1 (AC-11).
- `drill`: among RCs with a mastery row and `effective < 0.75` (or due), rank by priority `(1 − effective) · (1 + overdue_factor)`. **Weakest-RC guarantee (rev 2, AC-15):** with `d` drill slots, the first `ceil(5/6 · d)` drill picks (5 of 6 at the default plan) go to the weakest RC that has servable supply (neighbour-RC or least-recently-seen fallbacks count as supply, section 6.3 step 2); if several RCs are weak (`effective <= 0.35`) those picks go to the weak set with the weakest receiving the most. Only the remaining drill slots sample the next-weakest RCs (weights 0.7/0.2/0.1, seeded RNG). If the weakest RC becomes `secure` mid-session the guarantee moves to the next weakest.
- `frontier`: RCs with no row or `n < 3`, all `prerequisites` effectively >= 0.6, `cefr <= level_estimate + 1 level`; ordered by `cefr, position`.
- `review`: mastered RC with the earliest `due_at` (else oldest `last_seen`).
- AC-17: because `W`'s effective mastery rises after correct answers, its priority falls and it is classified as review once >= 0.75; no special-casing.

**Exercise choice for a target RC** (`Selector` + `Variety`):
1. Candidates: `exercises WHERE status='active' AND id IN (exercise_rule_contexts of RC)`, preferring `primary_rule_context_id = RC`; tier window: `tier == mastery.current_tier`, else nearest (never below the previous served tier for that RC unless the tier was demoted).
2. **Hard filters** (relaxed in the order given below only if empty; a relaxation logs `variety_relaxed{rule}` and enqueues a top-up **only when the relaxation is caused by item supply** (too few candidates); a relaxation caused by **frame exhaustion** (window or session-scope filter (b) emptied because the RC has few frames) logs the reason `frame_exhausted` and enqueues **no** top-up, since more items of the same frames would not help and would burn budget; it is reported in admin as a linguist to-do (more frames), AC-23): (a) not served to this user ever (unseen first; AC-19: never inside the last 50 served); (b) `frame_id` not among the user's last `W` served items for this RC, with the window **`W = min(15, frames_at_level_for_RC - 1)`** where `frames_at_level_for_RC` is the number of distinct `frame_id`s in the pool for this RC at the requested tier (so a thin catalogue never makes the filter empty by construction) (AC-21) **and not used earlier in this session for this RC** (AC-20a); (c) `head_lemma` not among the last 10 served for this RC and not in the last 5 of the session (AC-20b, A-6); **(d) domain rule (AC-20c, rev 2):** among the picks of the same RC in one session, picks 2 and 3 must use a domain not yet used for that RC (so any k >= 4 has >= 3 distinct domains); **(e) register rule (AC-20d):** the 4th pick of the same RC must use a register not yet used for it if only one has been used (so k >= 6 has >= 2 registers). Relaxation order when a filter empties the candidate set: first (e), then (d), then (c), then (b)-session-scope, then (b)-window, never (a)'s last-10 guard; then fall back to (1) neighbour RCs (same parent, then prerequisites), (2) least-recently seen exercise of the RC that is not in the last 10 served. A fallback never repeats an exercise of the last 10.
3. **Soft score** (weighted random draw from the top candidates; seed = hash(session id, position) so tests are reproducible): + work-related share toward `work_share_target`, + low `reports_count`, - high `served_count`, + tier closeness (domain/register novelty is now enforced by hard filters (d)/(e) and only used here as a tie-break).
4. **Tier ladder** (`Mastery` state `current_tier`): +1 when the last-5 accuracy of the RC >= 0.8 and at least 2 attempts since the last change, never when effective mastery <= 0.35; -1 when the last 5 contain >= 3 misses (AC-18).
5. Bind: insert `session_items` with `chip_order = ChipScrambler.scramble(chips, seed: item id)`; increment `exercises.served_count`.

**Supply check** (AC-23): after binding, if `unseen_supply(rc, user) < LOW_WATER (20)` -> `Content::TopUpJob.perform_later(rc_code:, reason: "low_supply")`.

### 6.4 Tier computation (A-19, AC-18)
`Content::Tier.compute(chip_count:, trap:, frame_cefr:) = clamp(1 + min(2, max(0, chip_count − 2)) + (trap ? 1 : 0) + frame_band, 1, 5)`, `frame_band` = 0/1/2 for A1-A2 / B1-B2 / C1. `trap` is computed by the Inflector (`Inflected#trap`): n-declension noun in an oblique case, or the answer string is identical for >= 2 cases of the same gap (syncretism, e.g. nom/akk feminine), or an umlaut plural class.

### 6.5 Guest -> account merge (AC-41, AC-42)

*Sign-up*: promotion in place (ADR-4), nothing to merge.

*Login (or `/auth/merge` with `confirm: true`)* with guest G and account A (after the confirmation rule of ADR-4), in one DB transaction, rows locked in ascending id order (`lock!`; a no-op on SQLite, which serialises writers):
1. If `user_merges` has a row for G: return its stored summary (`merged: false, already: true`); no changes. If G is not a guest, is A itself, or has `merged_into_id` set: 422/no-op.
2. `attempts`: `UPDATE user_id = A` for G's rows. **Conflict**: `(user_id, client_attempt_id)` collisions (same UUID on both sides, e.g. the client replayed): keep A's, delete G's attempt, its `attempt_rule_contexts`, `points_event(+topics)` and mark the session item; count in `stats.dropped_duplicates`.
3. `learning_sessions`, `session_items` (+ `user_id` on items): reassign. **Open-session conflict**: if both have `in_progress`, keep A's, set G's to `abandoned` (attempts stay counted). If only G has one, it moves over (continue where you left off).
4. `points_events` and `points_event_topics`: reassign `user_id`. Points are per attempt, `week_key`/`occurred_at` stay as originally earned, so weekly/topic boards stay truthful; `users.points_total`, `attempts_count`, `correct_count` of A are recomputed from the tables (not added) to stay idempotent. Totals: `A_total = A + G` (AC-42).
5. `masteries` (**union of attempts, not min/max**): for the union of RC ids touched by A's or G's masteries, delete G's rows and run `MasteryRebuilder.call(A, rc_ids:)`, replaying all of A's attempts (now including G's) in `answered_at` order through the pure fold. Stability, `due_at`, tier and `recent_results` come out of the same replay.
6. `group_memberships`: reassign unless A is already a member (then drop G's); `friend_groups.owner_id` G -> A.
7. `error_reports`: reassign; on `(exercise_id, user_id)` collision keep A's, add `times_reported`.
8. Display name: A keeps its own; if A has none and G has, copy it unless taken (then leave A unnamed). Level estimate: recompute from merged masteries; `placement_completed_at` = earliest non-null.
9. Retire G: `kind` stays `guest`, `merged_into_id = A`, all G tokens revoked, `last_seen_at` unchanged; insert `user_merges(source: G, target: A, stats)`. (`PurgeGuestsJob` deletes merged guests after 30 days; they own no rows by then.)
10. Issue a fresh session token for A (cookie replaced / token in response).
Idempotent because step 1 short-circuits, and every step is a reassign or a recompute. A property test merges random G into random A, compares with an independently built "single user with all attempts" and checks equality of attempts, points, masteries (within 1e-9); a second run is a no-op.

### 6.6 Points (AC-48, AC-49)
`points = Points.for(correct:, band:)`: 0 if wrong, else the primary RC's `points_band` (A1/A2 = 1, B1/B2 = 2, C1 = 3; strictly increasing in difficulty, A-12; never negative). `correct_typo` earns full points. **ß rule (rev 3, final bonus model):** `Points.for(correct:, band:, eszett_typed: false)`. When the expected answer contains `ß`: typing `ß` earns `band + eszett_bonus` (`config/learning.yml: points.eszett_bonus`, default **1**); typing `ss` (`correct_transliterated`) earns plain `band`, no bonus. No bonus when the expected answer has no `ß`, none for `ae/oe/ue`, none for wrong answers. The bonus is points only: mastery, tier and stability are unaffected and no one is penalised; leaderboards sum the awarded points. ß-expected is derived from the matched variant. `points_events` gets `base_points i` (band points) next to `points` (awarded, = base + bonus), so the breakdown is reconstructible. One `points_events` row per attempt (unique `attempt_id`); replay with the same `client_attempt_id` returns the stored feedback and creates nothing. Week key: `Leaderboards::Period.week_key(Time.current)` = ISO `cwyear-Www` of the Europe/Berlin local date. No streak, no daily goal, no reminder UI (AC-57).

### 6.7 Content pipeline (AC-10, AC-22 to AC-26)

```text
TopUpScanJob (every 30 min)
  for each active RC: supply = servable unseen exercises for "active learners" (activity in 14 days) whose mastery on RC is weak/due/frontier
  RCs with min_unseen < LOW_WATER (20) become Specs (varied domain/register/frame_family rotation, banned = recent head lemmas and frames), ordered by demand
TopUpJob(spec batch)
  provider = Claude if ANTHROPIC_API_KEY present, generator AND verifier model priced, and Budget allows; else Mock only if MOCK_FALLBACK is true (default true in dev/test, false in production)
  run = GenerationRun(status: running, reserved cost)         # budget reservation
  candidates = generator.generate(spec)                        # Claude: forced tool call returning N sentences
  for each candidate: report = Validators::Pipeline.run(candidate)
     ok -> Pool.insert! (status active, tags and answers derived by the Inflector, tier, digest)       # one transaction per exercise
     not ok -> run.rejection_reasons[reason] += 1; structurally valid candidates are stored with status 'rejected' and validator_results (30-day retention) so reasons are inspectable (AC-25)
  settle run (tokens -> cost_micros); update budget
```
**Validators, in order** (each returns pass/fail and a reason code stored in `validator_results`):
1. `Schema`: JSON shape, exactly one gap, chips/lemmas present, lengths (A1 sentence <= 15 words, AC-30).
2. `LexiconLevel`: every gap lemma exists in the lexicon at <= exercise cefr + `gap_extra_levels`; lexicon nouns/adjectives found in the rest of the sentence (found via the Inflector's reverse index) must be <= `vocab_ceiling`; unknown words outside the lexicon are allowed but counted (`unknown_word_ratio` > 0.35 rejects) and judged by the second pass. Limitation: the lexicon covers nouns/adjectives/80 verbs, so level control of other words rests on the prompt and the second pass.
3. `Cliche`: banned frames, cliche lemmas over `max_share` per RC, banned topics.
4. `Profanity`: `blocked_terms` and sensitive-content list.
5. `AnswerKey`: build `GapSpec` from the candidate, `Inflector.inflect`; the candidate's claimed answers must be a subset of the derived variants and the derived primary must equal the claim (else `answer_mismatch`); claimed RC set must equal derived (`tag_mismatch`); trigger exists in lexicon and `governs` includes the gap case (`trigger_mismatch`).
6. `Ambiguity` (rev 2: case, determiner **and number**): (i) the trigger must admit only the gap's case (Wechselpraeposition requires `direction`); (ii) for NP gaps no alternative determiner/case combination of the same chips may yield a different but grammatical answer (Inflector over the other cases governed by the trigger); (iii) **number must be forced by context**: the candidate must declare `number_cue {kind, text}` located **outside the gap** (finite verb agreement, numeral, quantifier, antecedent or equivalent, whitelist in `number_cues.yaml`, see `docs/data-formats.md` section 10); `Content::NumberCue.admits(sentence_outside_gap, case:, gender:)` returns the set of grammatical numbers admitted by the sentence and it must equal exactly `{gap.number}`. Chips never show a number cue (always singular lemmas). Frames with `case_locked: false` or without a number cue are rejected; the second pass is also asked whether the opposite number would be grammatical and `other_valid_answers` must be empty. The same check runs on every seed and on every stored pool item in a test (`test/lib/number_reading_test.rb`: flip `gap.number`, derive the alternative answer, assert the sentence is rejected for it).
7. `Dedup`: exact digest unique (a violation of the unique index `normalized_digest` is rescued and counted as rejection reason `duplicate`, never an exception); within the primary RC: token Jaccard of the normalised full sentence >= 0.8 (A-7) **or** char-trigram Dice >= 0.85 **or** same `(frame_id, head_lemma, answers[0])` -> reject (AC-22).
8. `FrameQuota`: no frame may account for more than 15% of an RC's active pool (diversity).
9. `SecondPass` (Claude; independent prompt; JSON verdict `{grammatical, natural, unambiguous, other_valid_answers[], level_ok, issues[]}`): any disagreement (or extra valid answer) rejects; skipped with `unverified = true` for mock/seed or when no key.
Learners are only served `active` exercises; a pool shortfall never blocks a session (fallbacks in 6.3).

**Mock generator.** Deterministic enumeration: for the spec's target RC, search gap shapes (case, gn/number, det_type, adj_count 0..2, noun from lexicon filtered by frame `noun_sem`, domain, cefr) whose derived facets include the RC; fill frame text slots by seeded choice; compute answers with the Inflector. The linguist's `frames.yaml` and `sem` tags prevent nonsense. `rake pool:fill_mock PER_RC=40` pre-fills the pool offline so that variety ACs can be exercised without an API key (400 seeds alone give ~2 per RC, far below the 20-sentence low-water mark).

### 6.8 Feedback note (AC-28 to AC-33)
1. `Diagnosis` yields wrong tokens with `given_facets` (from `Inflector#analyze(given, hint_lemma: expected.lemma)`) and `expected_facets`.
2. Look up the rule card of the RC that owns the first wrong slot (priority article > adjective > noun > pronoun); find the first `error_patterns` entry whose `when.expected`/`when.given` facet patterns match; fill placeholders (`{given}`, `{expected}`, `{trigger_de}`, `{gn_de}`, ...). No pattern: generic German template from `config/locales/de/notes.yml` chosen by the facet difference (case differs / gn differs / ending only / unknown form). Several wrong tokens: one sentence for the first, plus "Auch bei „x“ stimmt die Endung nicht." for the rest (max 2 sentences).
3. A1 learners (level estimate A1 or the RC is A1): only A1 allowed words + glossary, sentences <= 15 words (AC-30); a test renders every template with representative values and checks against `a1_allowed_words.txt` + `grammar_glossary.txt`.
4. Rule cards: one `RuleCardRef` per distinct RC tagged on the exercise (AC-28d). For correct answers a brief confirmation, cards only as optional "Regel ansehen" (AC-33).
5. (LLM polish removed in revision 3.) Any error returns the template text (AC-31 within 500 ms).

---

## 7. Security, authorization, secrets, observability

### 7.1 Security by default
| Concern | Measure |
|---|---|
| CSRF | `protect_from_forgery with: :exception` on all HTML controllers; API: Bearer exempt, cookie-authenticated unsafe requests need `X-CSRF-Token` (verified with `valid_authenticity_token?`), otherwise 403 `csrf_failed`. |
| Input validation | Strong params in HTML controllers; API params validated by small form objects (`ActiveModel`) mirroring OpenAPI; lengths and enums enforced in the model and by DB check constraints; request body cap 16 KB; JSON only for the API. |
| SQL | ActiveRecord parameterisation only; the two raw fragments (`RANDOM()`, aggregates) take no user input. |
| XSS | ERB auto-escaping; sentence/rule-card text from YAML or LLM is plain text (rule-card `**bold**` is converted by a tiny whitelist renderer that emits only `<strong>`); strict CSP (`default-src 'self'`; `script-src 'self'` + nonce for importmap; `style-src 'self'`; `connect-src 'self'`; `frame-ancestors 'none'`); `X-Content-Type-Options`, `Referrer-Policy: same-origin`, `Permissions-Policy` minimal. |
| Sessions/cookies | `lucke_token`: signed, permanent, HttpOnly, SameSite=Lax, Secure in production; `config.force_ssl = true` behind the PaaS proxy with `assume_ssl`; HSTS. Tokens stored hashed; revocation on logout/password change. |
| Passwords | bcrypt via `has_secure_password`, 10 to 72 bytes, generic login errors, throttles (section 0.3 of the contract), tokens revoked on reset. |
| Enumeration | Foreign ids give 404; public ids are random; groups give 404 to non-members; signup duplicate-email returns the same generic validation text as an invalid email. |
| Answer-key leakage | Item payloads exclude answers, RC codes, tags; answers appear only in feedback after grading and in admin endpoints; the HTML never embeds the key (grading is server-side). |
| Abuse | rack-attack throttles; guest creation throttle; display-name blocklist; reports rate limit; leaderboard needs a name; max 10 groups/user, 50 members/group; invite-code brute force limited (8 chars Crockford = 40 bits, 10 attempts / 10 min / user). |
| Privacy (GDPR) | Data kept: email + bcrypt digest, display name, learning data. No third-party scripts, fonts or analytics (self-hosted assets, system font stack unless ux decides otherwise). The cookie is strictly functional (identification of the learner's own progress); legal confirmation needed (R-9). `DELETE /me` erases the account and everything it owns (cascade in a service, tested). `/impressum` and `/datenschutz` static pages are mandatory in Germany: the product owner supplies the text. Logs contain no emails/passwords/answers beyond request ids (`filter_parameters`: `password`, `token`, `guest_token`, `authorization`, `answer`). |
| Dependencies | `bundler-audit` and `brakeman` in the check script (`bin/ci`); Dependabot-style updates are a devops task. |
| Admin | `role = admin`, granted **only** by `bin/rails admin:grant EMAIL=...` and removed by `bin/rails admin:revoke EMAIL=...` (no env-based auto-grant, no UI to self-promote); registered users only; admin endpoints require it; no separate admin app. Email verification is out of v1, so admin grant requires the operator to know the account is the intended one (the rake task prints the user's public id and creation time and asks for `CONFIRM=1`). |

### 7.2 Authorization matrix
See `docs/api-contract.md` section 3. Implementation: `Authentication::Resolver` (bearer first, then cookie) sets `Current.user` and `Current.auth_source`; `Authorization` concern offers `require_user!`, `require_registered!`, `require_admin!`, `require_display_name!`; all domain lookups are scoped through `Current.user` associations.

### 7.3 Secrets and configuration
Only environment variables (section 9.5); nothing in the repo. `SECRET_KEY_BASE` replaces Rails credentials (`config.require_master_key = false`). `ANTHROPIC_API_KEY` is read once by the generator factory, never logged, and the client strips `x-api-key` from any logged request. `.env` files are not used; local development exports variables in `env.sh`/shell.

### 7.4 Observability
- `lograge` one-line JSON per request with `request_id`, `user_id` (public), `duration`, `db`, `status`. Custom log events: `exercise_served{rc, fallback, duration_ms}`, `answer_graded{verdict, rc_codes}`, `generation_run{provider, accepted, rejected, cost_usd}`, `merge{attempts, points}`.
- `GET /up` (liveness), `GET /api/v1/health` (database, queue heartbeat via `SolidQueue::Process`, pool non-empty).
- Admin pool/budget/generation endpoints give the operational view (no metrics stack in v1).
- Errors: `Rails.error.subscribe` logs structured errors; an external error tracker is optional and out of v1.
- Performance budget (A-8): `exercise_served` p95 < 300 ms is asserted in a test over 200 requests on the seeded SQLite pool.

---

## 8. Testing strategy

### 8.1 Layers
| Layer | Tooling | Scope |
|---|---|---|
| Pure unit | Minitest, no DB (`test/lib`, run in < 5 s) | Inflector golden cells (every paradigm cell), every seed recomputed (AC-10), facets and decision table, `AnswerChecker` table (>= 120 rows) and mutation properties, `Mastery`/`Scheduler`/`Points`/`Plan` maths, `ChipScrambler` (200 samples for AC-1), `Tier`, `Similarity`, purity test of `lib/` |
| Model/service | Minitest + fixtures, transactional tests | merge algorithm (including property test), selector variety constraints (AC-19 to AC-23) on mock-built pools, session lifecycle (AC-34 to AC-38), reports (AC-59 to AC-62), budget (AC-26), top-up planning, leaderboard ranker vs brute force, week rollover with `travel_to` (AC-51), mastery decay with `travel_to` (AC-14) |
| Integration (HTML) | `ActionDispatch::IntegrationTest` + `assert_select`, Turbo Stream assertions | full learner flow without JavaScript: `GET /` -> start -> answer -> feedback -> recap -> weiter üben (5 in a row, AC-36); abandoned session (AC-37); DOM contract (one gap marker, chips, one input, one button; `aria-live`; focus target; `lang="de"`; German-only scan AC-27); PWA files (manifest fields, icons, service worker route, AC-65 static part) |
| Integration (API) | `ActionDispatch::IntegrationTest`, `json_schemer` against `docs/openapi.yaml` | every operation in the contract: status codes, bodies validated against schemas; bearer vs cookie parity (AC-44); error envelope; rate limits (rack-attack with memory store); OpenAPI file itself validated at test start |
| Simulation | Minitest, seeded RNG | synthetic learners (true weaknesses) against Selector+Mastery (weak RCs drilled more, tier rises, level convergence, mix averages over 20 sessions: AC-15 to AC-18); report goes to `docs/07-adaptive-engine.md` |
| System (browser) | Capybara + Selenium headless Chrome + `axe-core-capybara` | keyboard-only flow (AC-7, AC-66), 360x640 layout no horizontal scroll and 44 px targets (AC-8), 200% zoom (AC-67), axe on all screens at 360 and 1280 px, service worker registration |
| Manual/CI-later | Lighthouse | AC-65 installability and AC-66 Lighthouse a11y on the production build over HTTPS; Docker/Fly/Render deploy |

### 8.2 What is possible in the build environment
- Everything except the browser layer and the deploy artefacts runs on SQLite with `bin/rails test` (parallel workers; each has its own SQLite file). No network: WebMock `disable_net_connect!`; LLM calls are stubbed from recorded fixtures (`test/fixtures/files/claude/*.json`), including 429/5xx/timeout paths.
- **System tests**: `test/support/browser_availability.rb` detects Chrome/Chromium (`CHROME_BIN`, common paths, `which`) and a matching driver; if missing, system tests `skip` with a message (not fail). `bin/rails test:system` is a separate task so `bin/rails test` stays green without a browser. Whether Chrome exists in the user's environment is **unknown**; the orchestrator should check once (`which chromium google-chrome chromedriver`). Fallbacks: AC-7 is covered by an integration test of the DOM contract (form with a single text input, `autofocus`, Enter submits because it is a form with a submit button, `Weiter` is a `<button autofocus>` in the feedback frame); AC-66 by a Nokogiri-based lint (labels for inputs, `lang`, heading order, button names, `aria-live`, contrast tokens asserted from `tokens.css` with a WCAG ratio function); AC-8/67 can only be fully verified in a browser: they stay `skipped` in this environment and the QA report must say so.
- **Postgres**: not available; production-specific behaviour is covered by portability rules (ADR-3) and a CI recipe for later (GitHub Actions with a `postgres` service running `DATABASE_URL=... bin/rails test`).
- Test clock: `travel_to` everywhere; no `sleep`. Random: services accept `rng:`/seed; tests pass `Random.new(42)`.
- `bin/ci` = `bundle exec rubocop`, `brakeman -q`, `bundle audit`, `i18n-tasks health`, `bin/rails grammar:check`, `bin/rails test`, (`test:system` when a browser exists).
- Pin: `gem "minitest", "~> 5.25"`.

### 8.3 AC coverage map (owner of the behaviour -> primary test)
| ACs | Behaviour lives in | Primary test (U = unit, I = integration, S = system/browser, M = manual) |
|---|---|---|
| 1 | `ChipScrambler`, exercise partial | U 200-sample scramble; I DOM (one gap, chips, input, button) |
| 2 to 6, 63, 64 | `AnswerChecker`, `Inflector#known_form?` | U table + mutation properties |
| 7 | form markup, Weiter focus | I DOM contract; S keyboard flow when a browser exists |
| 8, 67 | CSS | S (skip without a browser); I asserts viewport meta and no fixed widths in CSS tokens |
| 9 | `Learning::Session.submit` | I (422, no attempt row) |
| 10 | `Inflector`, `SeedLoader`, validators | U all seeds + all pool rows recomputed |
| 11, 12 | `Placement`, `Session.start` | I + simulation |
| 13, 14 | `Mastery`, `MasteryStore` | U + service test with `travel_to` |
| 15 to 18 | `Plan`, `Selector`, tier ladder | simulation + service tests on mock pool |
| 19 to 21 | `Selector`/`Variety` | service tests (100 served, 5 sessions) |
| 22, 25 | `Validators::Dedup`, pipeline | U with deliberately broken candidates |
| 23, 24 | selector fallback, top-up enqueue, mock | service + I (no network; timing assertion) |
| 26 | `Budget` | service test with stubbed runs |
| 27 | I18n | `i18n-tasks`, rendered-text scan |
| 28 to 33 | `FeedbackNote`, rule cards | U (templates, A1 word-list check), I (feedback DOM), data check `grammar:check` |
| 34 to 38 | `Learning::Session`, recap | I + service |
| 39, 40 | `Authentication`, `Accounts::GuestBootstrap` | I (cookie flags, persistence across requests) |
| 41 to 43 | `Accounts::Signup/Login/MergeGuest` | service + property test for merge; I |
| 44, 45 | Resolver; OpenAPI | I (bearer parity, 401 envelope); parity tests (ADR-2) |
| 46, 47 | `Leaderboards::Query`, `DisplayName` | I |
| 48, 49 | `Points`, unique `attempt_id` | U + I double submit |
| 50 to 52, 56 | `Leaderboards::*` | service tests vs brute force; `travel_to` for week |
| 53 to 55 | `Groups::*` | I (403/404, leave) |
| 57 | no streak UI | I scan of rendered pages for forbidden words |
| 58 to 62 | `Reports::*` | I + service; rate limit via rack-attack |
| 65 | PWA files | I static checks; M Lighthouse |
| 68 | `Admin::` authorization, `users.role` / operator grant task | I (403 JSON / redirect HTML for non-admins) |
| 69 | legal pages, footer, cookie inventory (theme is `localStorage`, not a cookie) | I (200, footer link on every layout, cookie names asserted) |
| 70 | `Accounts::Erase`, `DELETE /me` / `DELETE /konto` | service + I (password re-authentication, cascade) |
| 71 | `Content::NumberCue`, `Validators::Ambiguity` | U loading `data/grammar/number_test_cases.yaml`; `test/lib/number_reading_test.rb` over seeds and pool |
| 72 | `Groups::RemoveMember`, invite rotation | I + service |
| 73 | `install` Stimulus controller, UA check | I (hint markup rules); M iOS Safari |
| 74 | `Leaderboards::GroupBoard` | service test with `travel_to` (points before joining count) |
| 75 | `Points` (`eszett_bonus`), `AnswerChecker` | U + service (bonus only for a correct `ß` in the expected answer) |
| 66 | markup | I lint; S axe; M Lighthouse |

---

## 9. Deployment

### 9.1 Local, one command
`source env.sh` (build env) then `bin/setup`: `bundle install` (with `BUNDLE_WITHOUT=production` configured), `bin/rails db:prepare`, `bin/rails grammar:sync grammar:seed`, `bin/rails pool:fill_mock PER_RC=40` (skippable with `SKIP_POOL_FILL=1`), then starts `bin/dev` (Puma + Solid Queue in Puma, `SOLID_QUEUE_IN_PUMA=1`). App at `http://localhost:3000`. No API key needed (mock generator). `docker compose up` runs the production image against Postgres (unverified here).

### 9.2 `Dockerfile` (multi-stage; derived from the Rails 8 template; NOT built here)
```dockerfile
# syntax=docker/dockerfile:1
ARG RUBY_VERSION=3.4.11
FROM docker.io/library/ruby:$RUBY_VERSION-slim AS base
WORKDIR /rails
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y curl libjemalloc2 libpq5 && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives
ENV RAILS_ENV="production" BUNDLE_DEPLOYMENT="1" BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test" LD_PRELOAD="/usr/local/lib/libjemalloc.so"

FROM base AS build
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libyaml-dev libpq-dev pkg-config && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives
COPY Gemfile Gemfile.lock .ruby-version ./
RUN bundle install && rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile --gemfile
COPY . .
RUN bundle exec bootsnap precompile app/ lib/
RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile

FROM base
COPY --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --from=build /rails /rails
RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash && \
    chown -R rails:rails db log storage tmp
USER 1000:1000
ENTRYPOINT ["/rails/bin/docker-entrypoint"]
EXPOSE 80
CMD ["./bin/thrust", "./bin/rails", "server"]
```
`.dockerignore` excludes `.git`, `storage/*.sqlite3*`, `tmp`, `log`, `node_modules`, `docs/*` **except** `docs/openapi.yaml` (served by the API), test artefacts. `data/grammar/` is copied into the image (it is app data). `bin/docker-entrypoint`: if `RUN_PREPARE_ON_BOOT=1` run `bin/rails db:prepare grammar:sync grammar:seed` before the server (default 1 in compose, 0 on Fly/Render, which migrate in the release step). `grammar:sync` and `grammar:seed` are idempotent and fast.

### 9.3 Fly.io (`fly.toml`; unverified here)
```toml
app = "lucke"
primary_region = "fra"

[build]

[deploy]
  release_command = "bin/rails db:prepare grammar:sync grammar:seed"

[env]
  RAILS_ENV = "production"
  RAILS_LOG_TO_STDOUT = "1"
  RAILS_SERVE_STATIC_FILES = "1"
  SOLID_QUEUE_IN_PUMA = "1"
  RAILS_MAX_THREADS = "5"
  WEB_CONCURRENCY = "0"
  RUN_PREPARE_ON_BOOT = "0"

[http_service]
  internal_port = 80
  force_https = true
  auto_stop_machines = "off"       # jobs and recurring tasks must keep running
  auto_start_machines = true
  min_machines_running = 1
  processes = ["app"]
  [http_service.concurrency]
    type = "requests"
    soft_limit = 100
    hard_limit = 150

  [[http_service.checks]]
    grace_period = "30s"
    interval = "30s"
    method = "GET"
    path = "/up"
    timeout = "5s"

[[vm]]
  memory = "1gb"
  cpu_kind = "shared"
  cpus = 1
```
Steps: `fly launch --no-deploy`; provision Postgres in the same region (Fly Managed Postgres or an external Postgres) and set `DATABASE_URL`; `fly secrets set SECRET_KEY_BASE=$(bin/rails secret) DATABASE_URL=... ANTHROPIC_API_KEY=... LLM_PRICES='{...}' APP_HOST=...`; after the first deploy run `fly ssh console -C "bin/rails admin:grant EMAIL=you@example.org CONFIRM=1"`; `fly deploy`. Keep a single machine while the cache is in-process (R-7).

### 9.4 Render (`render.yaml`; unverified here, plan names change, check the Render docs)
```yaml
services:
  - type: web
    name: lucke
    runtime: docker
    region: frankfurt
    plan: starter
    healthCheckPath: /up
    preDeployCommand: bin/rails db:prepare grammar:sync grammar:seed
    envVars:
      - key: DATABASE_URL
        fromDatabase: { name: lucke-db, property: connectionString }
      - key: SECRET_KEY_BASE
        generateValue: true
      - { key: RAILS_ENV, value: production }
      - { key: SOLID_QUEUE_IN_PUMA, value: "1" }
      - { key: RAILS_MAX_THREADS, value: "5" }
      - { key: RUN_PREPARE_ON_BOOT, value: "0" }
      - { key: ANTHROPIC_API_KEY, sync: false }
      - { key: GENERATION_DAILY_BUDGET_USD, value: "0.50" }
      - { key: APP_HOST, sync: false }
      - { key: LLM_PRICES, sync: false }
databases:
  - name: lucke-db
    region: frankfurt
    plan: basic-256mb
```

### 9.5 `docker-compose.yml` (local production-like run; unverified here)
```yaml
services:
  db:
    image: postgres:16
    environment: { POSTGRES_USER: lucke, POSTGRES_PASSWORD: lucke, POSTGRES_DB: lucke_production }
    volumes: [pgdata:/var/lib/postgresql/data]
    healthcheck: { test: ["CMD-SHELL", "pg_isready -U lucke"], interval: 5s, retries: 10 }
  web:
    build: .
    depends_on: { db: { condition: service_healthy } }
    ports: ["3000:80"]
    environment:
      DATABASE_URL: postgres://lucke:lucke@db:5432/lucke_production
      SECRET_KEY_BASE: dev-only-not-a-secret-change-me-0123456789abcdef0123456789abcdef0123456789abcdef
      FORCE_SSL: "0"
      SOLID_QUEUE_IN_PUMA: "1"
      RUN_PREPARE_ON_BOOT: "1"
      ANTHROPIC_API_KEY: ${ANTHROPIC_API_KEY:-}
volumes: { pgdata: {} }
```

### 9.6 Environment variables
| Variable | Required | Default | Purpose |
|---|---|---|---|
| `RAILS_ENV` | prod | `development` | |
| `SECRET_KEY_BASE` | prod | none | cookie signing/encryption |
| `DATABASE_URL` | prod | none | Postgres URL (dev/test use SQLite files) |
| `RAILS_MAX_THREADS` | no | 3 (use 5) | Puma threads; DB pool = this + 3 |
| `WEB_CONCURRENCY` | no | 0 | Puma workers (keep 0 while the cache is in-process) |
| `SOLID_QUEUE_IN_PUMA` | prod | unset | run the queue supervisor inside Puma |
| `FORCE_SSL` | no | `1` in prod | `config.force_ssl` with `assume_ssl`; `/up` is excluded from the SSL redirect; set `0` only behind plain HTTP (compose) |
| `APP_HOST` | prod (boot fails if unset) | none | host allow-list (`config.hosts`, with `/up` excluded from host authorization so platform health checks pass), invite URLs, mailer links |
| `RUN_PREPARE_ON_BOOT` | no | `0` | entrypoint runs `db:prepare grammar:sync grammar:seed` |
| `GRAMMAR_DATA_DIR` | no | `data/grammar` | override the data folder |
| `ANTHROPIC_API_KEY` | no | unset | enables Claude generation; unset = mock only |
| `ANTHROPIC_MODEL` | no | `claude-sonnet-5-5` | generation model (to be confirmed by the owner) |
| `ANTHROPIC_VERIFIER_MODEL` | no | = `ANTHROPIC_MODEL` | second-pass model (a cheaper one is recommended) |
| `LLM_PRICES` | with key | none (a model without an entry is never called) | JSON per-model price pairs `{"<model>":{"in_usd_per_mtok":X,"out_usd_per_mtok":Y}}`; replaces the two global price variables |
| `GENERATION_DAILY_BUDGET_USD` | no | `0.50` | hard daily cap across generation and verification (AC-26) |
| `TOPUP_ENABLED`, `TOPUP_LOW_WATER`, `TOPUP_BATCH_SIZE` | no | `1`, `20`, `8` | |
| `MOCK_FALLBACK` | no | `true` in development/test, **`false` in production** | use the mock generator when Claude is unavailable (no key, no price for generator AND verifier model, or budget spent). Production serves the seed bank and Claude output only unless set to `true` (demo deployments) |
| `SIMILARITY_JACCARD` | no | `0.8` | A-7 |
| `LEADERBOARD_CACHE_TTL` | no | `30` | seconds |
| `CLIENT_IP_HEADER` | prod | `Fly-Client-IP` on Fly, `X-Forwarded-For` (first untrusted hop) on Render; unverified, check the platform docs | header the throttles trust for the client IP; the app must only be reachable through the platform proxy |
| `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `MAIL_FROM` | v1 (password reset) | unset | password-reset mail |
| `RACK_ATTACK_ENABLED` | no | `1` | `0` only in local experiments |
| `SKIP_POOL_FILL` | no | unset | `bin/setup` skips the mock prefill |

### 9.7 Migrations and release procedure
1. Migrations are additive and backwards compatible with the running version (add column nullable -> backfill -> constrain in a later release). No destructive change and `grammar:sync` in the same release.
2. Release step (Fly `release_command` / Render `preDeployCommand`): `bin/rails db:prepare grammar:sync grammar:seed`. `grammar:sync` upserts `rule_contexts` and never deletes; `grammar:seed` upserts seed exercises by `(source, source_ref)` (bumping `content_version` on change, never touching counters).
3. Rule-context removal is `active: false` in the taxonomy; exercises tagged only with inactive RCs are retired by `grammar:sync`.
4. Rollback: redeploy the previous image; the additive migrations are compatible; for a bad content release re-run `grammar:seed` from the older data folder.
5. Backups: managed Postgres daily snapshots (provider setting); nothing else is stateful (no uploads).

---

## 10. Build plan (order for the engineers)

0. **Smoke test the environment** (5 minutes, before anything else): `source env.sh; ruby -v; rails -v; ruby -ryaml -ropenssl -rsocket -e 'puts :ok'; gcc --version; which chromium google-chrome chromedriver`. Verify that Psych returns the **string** `"n"` for a bare `n` key (`ruby -ryaml -e 'p YAML.safe_load("{n: 1, m: 2}")'`): the data files depend on it (`docs/data-formats.md`).
   *Scaffold:* in the repo root run `rails new . --name=lucke --database=sqlite3 --skip-git --skip-kamal --skip-jbuilder --skip-active-storage --skip-action-mailbox --skip-action-text --skip-docker --skip-solid` (answer `n` when asked to overwrite `README.md`, `CLAUDE.md`, `.gitignore`; check the flags with `rails new --help` because `--skip-solid` and `--skip-docker` are from memory, unverified here). Then: `bundle config set --local without production`, replace the Gemfile by Appendix A, `bundle install`, add Solid Queue (`bin/rails generate solid_queue:install`, name unverified; fallback: copy the gem's schema), convert `db/queue_schema.rb` into a normal migration so the queue lives in the primary DB, and make sure no `connects_to` for queue/cache/cable and no multi-database section remains in `config/database.yml`. Keep Action Mailer (password reset, v1) and Minitest scaffolding.
1. **Backend scaffold** (backend-engineer): app skeleton, `database.yml`, migrations for all tables in section 5, models with validations/associations, `Authentication::Resolver`, `Accounts::*`, error envelope and base API controller, rack-attack, OpenAPI helper and parity tests, health, i18n skeleton, CI script.
2. **Grammar core** (content-pipeline-engineer, with the linguist's data): `Grammar::*` loaders + `grammar:check`, `Inflector`, `AnswerChecker`, `TextNormalizer`, golden tests, `SeedLoader`, `Mock` generator + `pool:fill_mock`.
3. **Adaptive engine** (adaptive-engine-engineer): `Mastery`, `Scheduler`, `Plan`, `Selector`/`Variety`, `Placement`, `Learning::Session`, points, recap, simulation, leaderboards, groups.
4. **Pipeline online** (content-pipeline-engineer): validators, Claude client/generator (WebMock fixtures), `TopUp`, budget, reports/review queue, feedback notes.
5. **Frontend** (frontend-engineer, after `03-ux.md`): layout, exercise/feedback/recap/leaderboard/group/auth screens, Stimulus, PWA, a11y.
6. **QA**: run everything, report skipped browser tests honestly.
Parallelisable after step 1: 2 and 3 (adaptive can start with fixtures built by Mock once the Inflector lands) and 5 (against the API contract and DOM contract).

---

## 11. Risks (top first)

| ID | Risk | Likelihood / impact | Mitigation |
|---|---|---|---|
| R-1 | **Wrong German or wrong answer key reaches learners** (the product's credibility) | M / very high | keys come only from the Inflector; golden tests over every paradigm cell and seed; validator pipeline with deterministic key, trigger/ambiguity checks, dedup, optional independent second LLM pass; `unverified` flag visible in admin; "Fehler melden" pulls items instantly; reject => attempts excluded, masteries rebuilt. Linguist data reviewed by a native speaker (owner decision on reviewer, brief section 9.2). |
| R-2 | **Environment gap: tests run only on SQLite, production is Postgres; no Docker/Chrome verification** | H / high | portability rules (ADR-3) enforced by review + schema lint; only portable SQL; check constraints and partial indexes tested on SQLite; CI recipe with a Postgres service for later; honest "unverified" labels for Dockerfile/fly/render/compose and browser ACs in the QA report; first deploy is a staging deploy with a smoke script (`bin/rails runner script/smoke.rb`: serve 10 sessions, answer, boards). Known divergences: strict `GROUP BY`, text collation/sort of umlauts (never rely on DB ordering of user text), `ILIKE`/case rules (we use key columns), sequence/ID gaps, boolean literals. |
| R-3 | **Pool too thin for the variety ACs** (400 seeds for 150 to 400 RCs) | H / high | Mock generator with linguist-authored frames and `sem` tags, `pool:fill_mock` at setup; supply fallbacks (AC-23) and top-up; low-water alerts in admin; frames deliverable added to the linguist's list; semantic nonsense from the mock is the cost (mitigated by `sem` constraints and a `quality: mock` flag in the score). |
| R-4 | **Typo tolerance forgives a grammar error** or rejects honest typos | M / high | rule set of 6.1 (known-form index, suffix-zone guard, one token, >= 5 chars); mutation property tests over all seeds; keep tolerance parameters in `content.yml`; log `correct_typo` rate and review samples. |
| R-5 | **Mastery/selection tuning**: AC-15 to AC-18 interact (drill share, mix bands, tier ladder) | M / medium | pure, parameterised maths; simulation tests with tolerance as acceptance tests; parameters in `config/learning.yml`; adaptive engineer owns `docs/07-adaptive-engine.md`. |
| R-6 | **LLM cost, quality and availability** | M / medium | forced tool schema, budget reservation + daily cap, concurrency 1, retries/backoff, mock fallback, no LLM on the learner path; weak independence recorded when the verifier model equals the generator. |
| R-7 | **In-process cache and single-machine assumption** (rack-attack counters, board cache, Solid Queue in Puma) | M / low-medium | documented: one machine until scaling needs; moving to Solid Cache or a shared store is a config change; jobs are idempotent; `bin/jobs` can run separately. |
| R-8 | **SQLite write contention in development** (Puma threads + Solid Queue workers writing one file) | L / low | WAL + `busy_timeout` (Rails 8 defaults); tests use transactions and single-process parallelism per DB file; dev queue concurrency 1. |
| R-9 | **Privacy/legal**: cookie consent classification, Impressum/Datenschutz text, erasure | M / medium | strictly-functional cookie only, no analytics; `DELETE /me`; owner to confirm legal position; static pages stubs. |
| R-10 | **Hotwire specifics break accessibility or keyboard flow** (focus after Turbo Stream, `aria-live` timing) | M / medium | DOM/behaviour contract in api-contract section 4; integration tests on markup; system tests when a browser exists; axe on all screens. |
| R-11 | **Service worker serves stale authenticated pages / CSRF tokens** | L / high | network-only for HTML and API; cache only fingerprinted assets and `/offline`. |
| R-12 | **Native gem compile fails** in the build env (bcrypt, puma, bootsnap) | L / high | step 0 smoke test; fallback plan for password hashing documented in section 1. |
| R-13 | **Leaderboard abuse** (guest farms, offensive names) | M / low | name required, blocklist, throttles, admin can rename/lock (S2 extension), board shows only named users. |
| R-14 | **Rails 8.1 + minitest 6 / gem drift** | L / medium | pin `minitest ~> 5.25`, commit `Gemfile.lock`, bundler-audit. |
| R-15 | **AC-45 literal mismatch** with a Hotwire UI | certain / low | ADR-2 reinterpretation + parity tests; owner to confirm. |

---

## 12. Open questions for the product owner

*Revision 2: items 1 to 4, 6, 8 and 9 were decided in `docs/08-design-gate-decisions.md` (parity reading of AC-45, display names for everyone, group boards, model/budget, review skipped, lenient capitalisation, whole-sentence input unchanged). Still open: item 5 (frames, now also number cues), item 7 (legal text) and the new items below.*

1. **AC-45**: accept the parity-based reading in ADR-2 (the Hotwire UI uses HTML routes backed by the same services; every capability also exists in `/api/v1`)?
2. **Display names for registered users**: leaderboard participation requires a display name for *everyone* (not only guests). Acceptable?
3. **Group boards** count all of a member's points in the period, regardless of when they joined. Acceptable (alternative: only points after joining)?
4. ~~Models and budget~~ **Decided** (design gate): default model `claude-sonnet-5-5`, verifier configurable (default same as generator), daily cap 0.50 USD, per-model prices in `LLM_PRICES` (owner supplies the price pairs).
5. **Extra deliverable for the linguist**: `frames.yaml` plus `sem_classes.txt` (needed by the mock generator and variety); okay to add to the linguist's scope?
6. **Reviewer**: who reviews rule cards (`reviewed: true`) and flagged sentences (brief section 9 open question 2)? Needed before F3 acceptance.
7. **Legal pages and cookie position**: who supplies Impressum and Datenschutz text; confirm the functional-cookie-only stance.
8. **Capitalisation leniency**: typed lowercase nouns are accepted with a hint (not graded). Keep?
9. **Whole-sentence input** is treated as a format error without penalty. Keep?

---

## 13. Revision 2: design-gate changes (source: `docs/08-design-gate-decisions.md`)

This section is authoritative where it differs from earlier text.

### 13.1 Number-forced gaps (owner decision 1, blocker)
- Every exercise must have **exactly one grammatical number reading** for its gap. Number must be forced by something **outside the gap**: finite-verb agreement (`sind`, `haben`, `ist`), a numeral, a quantifier (`viele`, `jeder`), an antecedent (relative pronoun), a coordination such as `beide`. Chips never carry a number cue (noun chips are always the singular lemma, adjectives and determiners are lemmas).
- Data: frames and seeds declare `number_cue {kind, text}` (formats in `docs/data-formats.md` section 10); the closed cue lists live in `data/grammar/number_cues.yaml` (linguist deliverable).
- Code: `Content::NumberCue.admits(sentence_outside_gap, case:, gender:) -> Set` (pure, `lib/content/`; the positional algorithm is in `docs/data-formats.md` section 10.2 and summarised here); `Validators::Ambiguity` requires the set to equal `{gap.number}` (section 6.7, validator 6). Pronoun gaps (personal, reflexive) are number-fixed by the person key and need no cue; relative pronouns take number from the antecedent in the sentence (cue kind `antecedent`).
- Algorithm (positional): `Content::NumberCue.admits(sentence_outside_gap, case:, gender:) -> Set` (the gap noun's case and grammatical gender are known from the exercise; `sentence_outside_gap` is the sentence with the gap replaced by `___`). It starts with `{sg, pl}` and intersects the set with every cue that **bears on the gap**; a cue elsewhere in the sentence is ignored:
1. **Adjacent cue.** The token directly before the `___` (lower-cased) is checked against `numerals` and `quantifiers` (`ein paar` is a two-token entry). Hit in `.sg` -> `{sg}`, in `.pl` or `coordination.pl` -> `{pl}`. `kein`/`keine` are **ambiguous** (`keine Frau` / `keine Frauen`) and never count as a cue (the linguist removes them from `quantifiers.sg`; if still present the loader ignores them and `grammar:check` warns).
2. **Nominative gaps: the finite verb of the gap clause.** For `case: nom` the gap is the subject, so the first finite verb of **its own clause** agrees with it. Position depends on the clause type: main clause (V2) = the first token after the gap (or after a pre-gap element when the gap is not first); subordinate clause (starts with a conjunction such as `dass`, `weil`, `wenn`, `ob`, or a relative pronoun) = the **last** token of that clause (verb-final; with a separable or compound verb group the finite auxiliary stands last). The verb form is looked up in `verb_agreement.sg/pl`; forms in `ambiguous_forms` or unknown forms give no cue. Non-nominative gaps do **not** use verb agreement (the verb agrees with another noun).
3. **Clause after the gap (relative clause or anaphor).** If the text right after the gap clause begins with a relative pronoun matching the gap noun (`antecedent_markers.relative`: `{m: der, f: die, n: das, pl: die}`) or a personal pronoun (`antecedent_markers.personal`; also after `antecedent_markers.conjunctions`), the pronoun together with the finite verb of that clause must agree with the gap noun: `sg` is admitted only if the pronoun equals the entry for the gap's `gender` **and** the verb is an sg form; `pl` only if the pronoun is the `pl` entry **and** the verb is a pl form. Both the pronoun and the verb must be consistent, otherwise this cue yields no restriction (never a guess).
4. **Competing antecedent.** If another noun stands between the gap and the pronoun of step 3, and that noun could be the antecedent (same gender/number as the pronoun, looked up in a **noun-form index** built from the lexicon: surface form -> {gender, number, case}), the cue is discarded as unreliable and the item fails unless another cue (1 or 2) decides. Example: `Wir danken ___ des Chefs, die ...` is rejected because `Chefs` competes.
5. The result is the intersection. Empty (contradicting cues) is a lexicon/data error and fails loudly. A full set `{sg, pl}` means the sentence is ambiguous and the `Ambiguity` validator rejects it.

**Fixture.** `data/grammar/number_test_cases.yaml` (linguist-owned; fields `sentence`, `case`, `number`, `gender`, `admitted`, `valid`, `note`) is **THE** shared fixture: the Ruby test `test/lib/number_cue_test.rb` **must load it** and, for each row, assert `NumberCue.admits(sentence, case:, gender:) == admitted` and that rows with `valid: false` are rejected by the validator. The Python checker `script/grammar/numcheck.py` (same algorithm, used by `grammar:check` before Rails exists) passes the same file; if the two disagree the fixture wins and both implementations are fixed. No hand-written duplicate cases in Ruby.
- Tests: `test/lib/number_reading_test.rb` runs over **every seed and every active pool exercise**: it flips `gap.number`, derives the alternative answer and asserts `NumberCue.admits` rejects the flipped reading (exactly one reading); plus unit rows for each cue kind and negative rows (a sentence with no cue must fail).

### 13.2 Admin and login throttle (blocker 2)
Admin only through `bin/rails admin:grant EMAIL=... CONFIRM=1` / `admin:revoke`; `ADMIN_EMAILS` is removed everywhere. Login throttle keys are **IP+email** (5 / min, 20 / hour) and IP alone (30 / min); never email alone, so nobody can lock a victim out by hammering their address.

### 13.3 Reports ("Fehler melden") policy (owner decision 2; replaces the old AC-59/60 handling)
1. **Immediate hide for the reporter.** The report row itself is the exclusion: the selector never serves an exercise the user reported (`NOT EXISTS error_reports (user, exercise, counted)`), and an unanswered item is swapped for a replacement of the same rule-context (`session_items.replaced_reason = 'reported'`).
2. **Quarantine for everyone** (`exercises.status = flagged`, no longer served) as soon as there are reports from **2 distinct users, or 1 report from a registered (non-guest) user whose account is older than 24 hours** (younger accounts need 2 distinct reporters). Quarantined exercises enter the admin queue; approve re-activates, reject retires.
3. **Reporting never erases misses.** A reporter's attempt on the reported item keeps `counts_for_mastery = true` and its points. Only an **admin rejection** of the sentence sets `excluded_reason = 'retired'` on its attempts (answer-key bug) and queues the mastery rebuild.
4. **Daily cap:** at most **20 report-based exclusions per user per day** (Europe/Berlin). Reports beyond the cap are still stored (`counted = false`, visible to admins) but neither hide the item nor count toward quarantine. The existing 20 / hour request throttle (A-13) stays.
5. Repeat reports by the same user on the same exercise merge (`times_reported`, AC-61).
6. API: `POST /items/{id}/report` response gets `quarantined` (bool) and `hidden_for_you` (bool); `replacement` for the unanswered item (swapped in place) and for an answered current item (the next slot is bound to a same-RC replacement, AC-60); `null` when the round is finished.

### 13.4 Frame assignment for LLM output (major 4)
- `frame_id` drives the variety rules, so every active exercise needs one. The Claude generator is **frame-driven**: `Content::SpecPlanner` picks a frame from `frames.yaml` (compatible with the target RC, domain, register, level, and **number cue**) and the prompt contains the frame text as a **skeleton** plus its trigger and cue; Claude writes one realisation per requested slot variation.
- `Validators::FrameConformance` (new, after `Schema`): the candidate must echo `frame_id`, its trigger id and gap case must equal the frame's, its gap shape must be allowed by the frame's `gap` constraints, and the number cue must match. Conforming candidates inherit `frame_id`. Candidates that deviate but are otherwise valid are **not** rejected: they get a derived family id `llm:<trigger.kind>:<trigger.id>:<case>` (so the 15%-per-frame quota and the 15-item window still bite); candidates without any trigger are rejected.
- **Per-RC frame target >= 12** (`TOPUP`/admin warning below 12 distinct frame ids with active items): reached with **broad cross-RC frames** (one frame text serves many RCs by varying the gap shape); the linguist's `frames.yaml` target is >= 12 distinct frames per RC (data-formats section 7/10).

### 13.5 Cost guard
See ADR-7 (rev 2): per-model prices, reservation for every call including the verifier, one reservation per HTTP attempt, kept on timeout/5xx/529 and released on 400/401/403/429, no reservation without a key, `ReapGenerationRunsJob`, default cap 0.50 USD, seed bank + mock carry the load at first.

### 13.6 Throttling and client IP (major 6)
- **Guest rows are created lazily**: `GET /` does not create anything. The guest (and cookie) is created at the first state-changing click (`POST /runden`, or `POST /auth/guest` for API clients). The pre-click page needs no identity. (AC-39 reading: "within one click, no wall; identity cookie set at that click"; flagged to the product-strategist.)
- Guest-creation throttle: **120 / hour / IP** (schools and NAT) plus a global guest-creation ceiling that is **alert-only** (above 5,000 guests / hour an admin warning and a log line, never a `429`, so a real spike or a school class is not locked out; existing guests are unaffected).
- Client IP: `CLIENT_IP_HEADER` (Fly: `Fly-Client-IP`; Render: first `X-Forwarded-For` hop, **unverified**, check platform docs). `Rack::Attack` derives the IP only from that header when `TRUSTED_PROXY=1`, otherwise from `request.remote_ip`. The app must not be reachable except through the platform proxy.
- Token-keyed limits use the token **only after it validated** (a digest found in `auth_tokens`); requests with unknown or invalid tokens fall into the IP-keyed bucket, so attackers cannot mint unlimited buckets by sending random bearer strings.

### 13.7 Moderation and group tools (major 8)
- **Names.** Admin can rename or lock a name: `PATCH /admin/users/{user_id}` `{display_name?, name_locked?}`; locked users cannot change their name (`name_locked` -> 403 `name_locked`). Any user can report a name: `POST /users/{user_id}/report` `{category, note}` (target id comes from the leaderboard row `user_id`); reports appear in `GET /admin/reports?kind=name`. Names are discouraged to be real names (hint text in the UI); blocklist `data/grammar/blocklist_de.txt` (linguist).
- **Groups.** Owner can kick: `DELETE /groups/{id}/members/{user_id}`; rotate the invite code (also refreshes the 30-day expiry): `POST /groups/{id}/invite/rotate`. Codes expire 30 days after creation/rotation (`invite_expires_at`); expired = `invalid_invite_code`. Example codes use the valid alphabet (`K7M2-QX9R` contains no I, L, O, U).
- **Admin queue UI contract** (S2, now in v1 scope): sentences (`GET /admin/reports?kind=sentence`, quarantined first), name reports, rule cards with the **unreviewed flag** (`GET /admin/rule_cards`, read-only list of cards with `reviewed`, `reviewed_by`), pool/budget, generation runs.

### 13.8 Accounts, legal, PWA (majors 9/10)
- **Delete account**: `DELETE /me` requires re-authentication: registered users send `{password}` in the body; guests (no password) send header `X-Confirm-Delete: true`. **Change password**: `PATCH /me/password` `{current_password, new_password}` (revokes other tokens). **Forgot password** (`POST /auth/password_reset`, `.../confirm`, HTML `/passwort/vergessen`, `/passwort/zuruecksetzen/:token`) is **in v1** (mailer via SMTP env; email verification itself stays out of v1).
- **Legal routes** `/impressum`, `/datenschutz`: pages with clearly marked placeholder text the owner must replace. DSGVO **data export is not in v1** (documented waiver, post-launch); a cheap `bin/rails user:export USER=usr_...` task (JSON of the user's rows) may be added.
- **Cookie inventory** (all strictly functional): `_lucke_session` (Rails session cookie: flash and CSRF), `lucke_token` (guest or login token), `lucke_pending_merge` (30 min), and no cookie for the theme (it is `localStorage`, per-viewer convenience). No analytics or third-party cookies.
- **PWA install hint**: shown only to **registered** users and never before one completed round; guests (notably on iOS, where Safari storage can be cleared) see "Erst Fortschritt speichern" first. S1 offline depth unchanged (shell + `/offline`, no exercise prefetch).

### 13.9 Minors
| # | Change |
|---|---|
| GET with side effect | HTML: `GET /runden/:id/uebung` is **read-only** (shows the current unanswered item, or the last answered item with its stored feedback and a "Weiter" form). Binding the next item is `POST /runden/:id/weiter` (button_to, Turbo Stream/redirect). The API already used POST. The UX doc's "Weiter as GET link" is superseded. |
| Top-50 tie-break | the cut at 50 is made on the deterministic order (points desc, `achieved_at` asc, user id asc); rank numbers can repeat across the cut; users tied with the 50th but ordered after it are not shown (their rank is shown in `me`). |
| MasteryMap | each topic carries aggregate `state` and `level` (evidence-weighted mean of its practised RCs; `new` if none) so the UI (S6) can sort and colour groups without client maths. |
| Cookie inventory | 13.8. |
| CSP nonces | `config.content_security_policy_nonce_generator = ->(req) { SecureRandom.base64(16) }`, `config.content_security_policy_nonce_directives = %w[script-src]` (importmap and the inline theme script carry the nonce); no inline styles (the UX theme uses `data-theme` attributes). |
| APP_HOST, FORCE_SSL, `/up` | env table; `/up` is excluded from host authorization and SSL redirect so Fly/Render health checks work. |
| Digest uniqueness | `duplicate` rejection reason (validator 7). |
| 429 / 403 in OpenAPI | every operation documents 403 (`csrf_failed`) for cookie callers where applicable and 429; done in `docs/openapi.yaml`. |
| Session expiry | 7 days (ADR-5). |
| Empty-answer text | one text everywhere: "Bitte schreib eine Antwort." (API `empty_answer` message too). |
| Parser check | The brief's "morphology/parser check where feasible" was **judged infeasible** for v1: no mature pure-Ruby German morphological parser exists and native/Python dependencies are excluded by the stack and the build environment. It is replaced by the deterministic Inflector (answer key, tags, known forms) plus the independent second LLM pass; revisit if a Hunspell word list is added. |
| Docs drift | `CLAUDE.md` and `README.md` now say the app lives at the repo root; the SUPERSEDED banner of `docs/02a-stack-options.md` is on line 1. |
| Rule-card review (decision 4) | cards ship `reviewed: false` with a visible admin flag; AC-32 is "cards carry a reviewed flag; unreviewed is visible in admin"; native-speaker review is post-launch. `grammar:check` warns (does not fail) on unreviewed cards. |
| AC-14 fixture stability | the decay test builds its own `masteries` row with fixed values (`evidence_succ 6.0`, `evidence_fail 1.0`, `stability_days 2.0`, explicit `last_seen_at`), never a randomly produced state, and asserts `effective(t + 30 d) < effective(t)` (holds because `p̂ > 0`, `lambda < 1`, `R = 2^-15`) and `due?`. The test fails loudly if the fixture has `p̂ = 0`. |
| A-3 / AC-64 | narrowed in ADR-8/section 6.1; limitation recorded for assumptions A-3. |
| Display names | required for any user to appear on boards (decided); discouraged real names (UI hint); blocklist file owner = linguist. |
| Group boards | board counts the member's points for the board's period; all-time boards include pre-join points. |
| Capitalisation | lenient (kept), documented in 6.1. |

## Appendix A: Gemfile (target)

```ruby
source "https://rubygems.org"
ruby file: ".ruby-version"                     # 3.4.11

gem "rails", "~> 8.1.4"
gem "propshaft"
gem "puma", ">= 6.0"
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"
gem "bcrypt", "~> 3.1"
gem "solid_queue", "~> 1.7"
gem "rack-attack", "~> 6.8"
gem "rails-i18n", "~> 8.1"
gem "lograge", "~> 0.15"
gem "bootsnap", require: false
gem "thruster", require: false
gem "tzinfo-data", platforms: %i[windows jruby]

group :production do
  gem "pg", "~> 1.5"                            # unavailable in the build env: bundle config without production
end

group :development, :test do
  gem "sqlite3", ">= 2.1"
  gem "debug", platforms: %i[mri windows], require: "debug/prelude"
  gem "brakeman", require: false
  gem "bundler-audit", require: false
  gem "rubocop-rails-omakase", require: false
end

group :test do
  gem "minitest", "~> 5.25"                     # NOT 6.x
  gem "webmock"
  gem "json_schemer", "~> 2.5"
  gem "capybara"
  gem "selenium-webdriver"
  gem "axe-core-capybara"
  gem "i18n-tasks"
  gem "climate_control"
  gem "simplecov", require: false
end
```

## Appendix B: Key configuration snippets

`config/application.rb`: `config.load_defaults 8.1`, `config.autoload_lib(ignore: %w[tasks])`, `config.time_zone = "Berlin"`, `config.i18n.default_locale = :de`, `config.i18n.available_locales = [:de]`, `config.i18n.fallbacks = false`, `config.active_job.queue_adapter = :solid_queue` (test: `:test`), `config.cache_store = :memory_store, { size: 64.megabytes }` (production and development), `config.hosts` from `APP_HOST` in production, `config.action_dispatch.default_headers` for security headers.

`config/puma.rb` (Rails 8 default plus): `plugin :solid_queue if ENV["SOLID_QUEUE_IN_PUMA"]`; `threads` from `RAILS_MAX_THREADS`.

`config/recurring.yml` (production and development):
```yaml
production:
  topup_scan:      { class: Content::TopUpScanJob,           schedule: every 30 minutes }
  expire_sessions: { class: Maintenance::ExpireSessionsJob,  schedule: every hour }
  purge_guests:    { class: Maintenance::PurgeGuestsJob,     schedule: every day at 3am }
  purge_tokens:    { class: Maintenance::PurgeTokensJob,     schedule: every day at 3:20am }
  purge_rejected:  { class: Maintenance::PurgeRejectedCandidatesJob, schedule: every day at 3:40am }
  clear_finished:  { command: "SolidQueue::Job.clear_finished_in_batches(sleep_between_batches: 0.3)", schedule: every hour at minute 12 }
```

`config/learning.yml` (defaults named in section 6): `gamma 0.92`, `k_prior 2`, `lambda 0.6`, `theta 0.85`, `stability {initial 1.0, correct_x 2.0, wrong_x 0.5, min 0.5, max 180}`, `thresholds {weak 0.35, mastered 0.75, prereq 0.6}`, `plan {drill 6, frontier 3, review 1}`, `placement_target 20`, `variety {no_repeat_window 50, frame_window 15, lemma_window 10, session_lemma_window 5}`, `low_water 20`.

`config/content.yml`: `jaccard 0.8`, `trigram_dice 0.85`, `frame_share_max 0.15`, `unknown_word_ratio_max 0.35`, `batch_size 8`, `typo {min_len 5, max_distance 1, max_tokens 1}`.

`config/routes.rb` (shape): `root "home#show"`; German resources for the HTML routes (section 4 of the contract); `namespace :api { namespace :v1 { ... } }` with `defaults: { format: :json }`; PWA routes; `/g/:code`; `mount` nothing else. Solid Queue's `mission_control-jobs` (verified 1.3.1) is deliberately not mounted in v1.
