# Lücke

A German grammar trainer. Each exercise is a sentence with one gap. Under it sit the words that belong in the gap, in base form and scrambled (`klein`, `Mann`, `der`). The learner types the whole inflected phrase (`dem kleinen Mann`). The app teaches the rule behind the answer, tracks mastery per rule-context (case, gender, number, declension), and picks the next sentence from what the learner is weak at.

- Scope v1: articles, pronouns, noun endings, adjective endings; levels A1 to C1. UI, rule cards and feedback are German only.
- Stack: Ruby 3.3.6, Rails 8.1, Hotwire, Solid Queue (inside Puma), SQLite in development/test, PostgreSQL in production.
- Guests can play at once; registration (email + password) is optional and merges progress. JSON API under `/api/v1` (contract: `docs/openapi.yaml`, also served at `/api/v1/openapi.yaml`).
- Status, MUST criteria and known gaps: `docs/06-release-notes.md`. Design: `docs/`.

## Prerequisites

- Ruby 3.3.6 (see `.ruby-version`) and Bundler 4.0.23 (the one in `Gemfile.lock`; Bundler installs it on demand).
- Python 3 with PyYAML, only for `script/grammar/validate_all.py` (data check in CI).
- Docker with Compose, only for the container run.
- No API key is needed to run locally: without `ANTHROPIC_API_KEY` the app serves the seed sentences plus an offline mock pool.

## Quick start (local, SQLite)

```sh
git clone <repo-url> lucke && cd lucke
bundle config set --local without production   # pg is only needed in production
bin/setup                                       # install gems, create DB, load grammar data, fill the mock pool (~2 min first run)
```

`bin/setup` ends by starting the server (`bin/dev`: Puma with the Solid Queue supervisor inside it). Open <http://localhost:3000>. Use `bin/setup --skip-server` to only prepare, then `bin/dev` later. `SKIP_POOL_FILL=1 bin/setup` skips the mock pool (seed sentences only, 749 of them).

## Tests and checks

```sh
bin/rails test                                  # 744 runs on SQLite, about 6 minutes on 2 cores
bin/rails test:system                           # browser tests; they skip themselves without Chrome/chromedriver
bin/rubocop
bin/brakeman --quiet --no-pager --exit-on-warn
bundle exec i18n-tasks health
python3 script/grammar/validate_all.py          # data/grammar consistency
bin/rails grammar:check                         # same data, Ruby side
bin/ci                                          # all of the above in order (config/ci.rb)
```

CI (`.github/workflows/ci.yml`) runs lint/brakeman/audits/i18n, the grammar data check, the suite on SQLite and on PostgreSQL 16, and a Docker build.

## Run the production image locally

```sh
docker compose up --build        # app + PostgreSQL 16, then http://localhost:3000
```

Compose sets throwaway secrets, `FORCE_SSL=0`, `MOCK_FALLBACK=true`, and `MOCK_POOL_PER_RC=20` (the first start fills the mock pool, a few minutes). Cookies are `Secure`; Chrome and Firefox accept them on `localhost`, Safari does not, so test with Chrome/Firefox. Set `ANTHROPIC_API_KEY` and `LLM_PRICES` in your shell to try live generation.

The image runs as user 1000, serves on `HTTP_PORT` (8080) through Thruster, and runs Solid Queue inside Puma (`SOLID_QUEUE_IN_PUMA=1`), so there is one process to deploy. Keep it to one instance and `WEB_CONCURRENCY=0`: rate-limit counters and the leaderboard cache are in-process.

## Environment variables

Read in code (`config/application.rb`, `config/environments/production.rb`, `config/puma.rb`, `config/database.yml`, `Content::Settings`, `Throttling::RequestIdentity`, `lib/grammar/data.rb`). A sample is in `.env.example`.

| Variable | Required | Default | Purpose |
|---|---|---|---|
| `RAILS_ENV` | prod | `development` | Set to `production` when deployed. |
| `SECRET_KEY_BASE` | prod | none | Cookie signing and encryption. Generate with `bin/rails secret`. The app has no encrypted credentials, so `RAILS_MASTER_KEY` is not used. |
| `DATABASE_URL` | prod | none | PostgreSQL URL. Development and test use SQLite files in `storage/`. |
| `APP_HOST` | prod (boot fails without it) | none | Public host name without scheme, e.g. `lucke.example.org`. Host allow-list, mailer links. `/up` is exempt. |
| `FORCE_SSL` | no | `1` | Redirect to HTTPS and send HSTS. `0` only for plain HTTP (compose). `/up` is exempt. |
| `SOLID_QUEUE_IN_PUMA` | prod | unset (`bin/dev` sets it) | Run the job supervisor inside Puma. Needed for top-up and cleanup jobs. |
| `RAILS_MAX_THREADS` | no | 5 | Puma threads; DB pool is this + 3. |
| `WEB_CONCURRENCY` | no | Puma default (1 process) | Keep unset or `0`. |
| `JOB_CONCURRENCY` | no | 1 | Solid Queue worker processes (`config/queue.yml`). |
| `PORT` | no | 3000 | Puma port. Under Thruster it is set by Thruster; use `HTTP_PORT` to change the public port. |
| `HTTP_PORT` | no | 8080 (image) | Thruster listen port. Fly uses 8080, Render 10000. |
| `RAILS_LOG_LEVEL` | no | `info` | |
| `APP_VERSION` | no | `dev` | Shown by `/api/v1/health`. |
| `TRUSTED_PROXY` | no | unset | `1`: take the client IP for rate limiting from `CLIENT_IP_HEADER`. Only when the app is reachable solely through the platform proxy. |
| `CLIENT_IP_HEADER` | with `TRUSTED_PROXY=1` | none | `Fly-Client-IP` on Fly. For Render, see the note below. Without it Rails' `remote_ip` is used. |
| `RACK_ATTACK_ENABLED` | no | `1` | `0` disables throttling (local experiments only). |
| `GUEST_CEILING_PER_HOUR` | no | 5000 | Alert-only ceiling for new guests per hour (logs, no 429). |
| `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` | no | unset, port 587 | Password-reset mail. Without `SMTP_ADDRESS` mails are only written to the log, so reset links never reach users. |
| `MAIL_FROM` | no | `Lücke <no-reply@localhost>` | Sender of mails. |
| `ANTHROPIC_API_KEY` | no | unset | Enables Claude generation and verification. Unset: no Claude call is ever made. |
| `LLM_PRICES` | with the key | none | One-line JSON: `{"claude-sonnet-5-5":{"in_usd_per_mtok":X,"out_usd_per_mtok":Y}}`. A model without an entry is never called, so set prices for the generator and the verifier model. Take the numbers from Anthropic's pricing page; the ones in `.env.example` are an example. |
| `ANTHROPIC_MODEL` | no | `claude-sonnet-5-5` | Generator model. |
| `ANTHROPIC_VERIFIER_MODEL` | no | same as `ANTHROPIC_MODEL` | Second-pass model (a cheaper one is recommended). |
| `GENERATION_DAILY_BUDGET_USD` | no | `0.50` | Hard daily cap across generation and verification (day = Europe/Berlin). |
| `MOCK_FALLBACK` | no | `false` in production, `true` in dev/test | Use the offline mock generator when Claude is unavailable (no key, no price, budget spent). Production then serves only seeds and stored pool. Set `true` for demo deployments. |
| `TOPUP_ENABLED`, `TOPUP_LOW_WATER`, `TOPUP_BATCH_SIZE` | no | `1`, 20, 8 | Background pool top-up (every 30 minutes). |
| `SIMILARITY_JACCARD` | no | 0.8 | Near-duplicate threshold for generated sentences. |
| `GRAMMAR_DATA_DIR` | no | `data/grammar` | Override the grammar data folder. |
| `RUN_PREPARE_ON_BOOT` | no | `0` | Docker entrypoint runs `db:prepare grammar:sync grammar:seed` before the server. `1` in compose; `0` on Fly/Render, whose release step does it. |
| `MOCK_POOL_PER_RC` | no | unset | Docker entrypoint, with `RUN_PREPARE_ON_BOOT=1`: also run `pool:fill_mock` up to this many sentences per rule-context. Demo only. |
| `SKIP_POOL_FILL`, `PER_RC` | no | unset, 20 | `db:seed` / `bin/setup`: skip or size the mock pool. |

Old names `LLM_DAILY_BUDGET_USD`, `LLM_GENERATOR_MODEL`, `LLM_VERIFIER_MODEL` and `FEEDBACK_LLM_POLISH` are ignored; the app logs a warning at boot if they are set.

## Operations

```sh
# Make an account an admin (review queue at /admin/meldungen). Run without CONFIRM=1 first: it prints the account and changes nothing.
bin/rails admin:grant EMAIL=you@example.org
bin/rails admin:grant EMAIL=you@example.org CONFIRM=1
bin/rails admin:revoke EMAIL=you@example.org

# Content pool
bin/rails pool:stats                               # active sentences per source
bin/rails content:topup PLAN=1                     # show what a top-up would do, spend nothing
bin/rails content:topup                            # run it now (provider is chosen from key, prices, MOCK_FALLBACK)
bin/rails content:topup RC=ART.DAT.F.DEF PROVIDER=mock   # one rule-context, force a provider
bin/rails pool:fill_mock PER_RC=40                 # offline mock sentences
bin/rails pool:dedup_text                          # retire repeated sentence texts
bin/rails content:reap                             # settle stuck generation reservations
bin/rails grammar:sync grammar:seed                # reload data/grammar (idempotent, runs on every deploy)
```

On a deployed machine prefix with the platform shell, e.g. `fly ssh console -C "bin/rails admin:grant EMAIL=you@example.org CONFIRM=1"`.

## Deploy

Both targets run the same Docker image, a managed PostgreSQL, and a release step that migrates and loads the grammar data. None of this has been deployed from the build environment (no Docker daemon there); treat the first deploy as a staging deploy and check `/up`, a guest round, sign-up and the admin task.

### Fly.io (`fly.toml`)

```sh
fly launch --no-deploy --copy-config --name <app-name>     # keep fly.toml; edit app/region if needed
# Create a Postgres in the same region (Fly Managed Postgres or an external one) and attach it or note its URL.
fly secrets set SECRET_KEY_BASE="$(bin/rails secret)" DATABASE_URL="postgres://..." APP_HOST="<app-name>.fly.dev"
# optional: ANTHROPIC_API_KEY=... LLM_PRICES='{"claude-sonnet-5-5":{"in_usd_per_mtok":..,"out_usd_per_mtok":..}}' SMTP_ADDRESS=... SMTP_USERNAME=... SMTP_PASSWORD=... MAIL_FROM=...
fly deploy
fly ssh console -C "bin/rails admin:grant EMAIL=you@example.org CONFIRM=1"   # after you registered that account
fly scale count 1
```

`fly.toml` sets `release_command` (db:prepare + grammar), the `/up` health check, `Fly-Client-IP` with `TRUSTED_PROXY=1`, daily budget 0.50 USD, `MOCK_FALLBACK=false`, and never auto-stops the machine (jobs must keep running).

### Render (`render.yaml`)

1. New > Blueprint, select the repository. It creates the web service `lucke` (Docker, Frankfurt) and the database `lucke-db`.
2. Fill the variables marked "sync: false": `APP_HOST` (e.g. `lucke.onrender.com`), and optionally `ANTHROPIC_API_KEY`, `LLM_PRICES`, `SMTP_*`, `MAIL_FROM`. `SECRET_KEY_BASE` is generated, `DATABASE_URL` comes from the database.
3. After the first deploy, open the service shell and run the `admin:grant` command above.

Client IP behind Render is unverified: `render.yaml` leaves `TRUSTED_PROXY=0`, so rate limits use Rails' `remote_ip`. Check Render's docs for the header that carries the real client IP, then set `TRUSTED_PROXY=1` and `CLIENT_IP_HEADER` to it. Never trust a client-supplied header when the app is reachable directly.

### Any other host

Build the `Dockerfile`, provide `DATABASE_URL`, `SECRET_KEY_BASE`, `APP_HOST`, run `bin/rails db:prepare grammar:sync grammar:seed` once per release, serve with the default `CMD`, health check `GET /up`, terminate TLS in front (the app assumes HTTPS).

Rollback: redeploy the previous image; migrations are additive. Backups: use the provider's daily Postgres snapshots; nothing else is stateful.

## Layout

`app/` Rails app (controllers HTML + `api/v1`, services, presenters) | `data/grammar/` rule cards, taxonomy, seed sentences, lexicon (single source for content) | `lib/grammar/` inflector and checker | `script/grammar/` Python data builders and validators | `script/qa/` QA scripts | `docs/` brief, architecture, UX, API contract, QA report, release notes.

### Stored exercises heal themselves
Exercises store a copy of their chips. When `lib/grammar/inflector.rb`, `data/grammar/lexicon.yaml` or `paradigms.yaml` change, the next boot (dev or production) recomputes the stored chips automatically (`config/initializers/rechip_on_boot.rb`, marker in `ar_internal_metadata`). Opt out with `SKIP_RECHIP_ON_BOOT=1`; run by hand with `bin/rails exercises:rechip`. New grammar data (seeds, rule cards) still needs `bin/rails grammar:sync grammar:seed`, which `bin/setup` and the Docker entrypoint run for you.
