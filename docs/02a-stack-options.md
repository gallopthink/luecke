> **SUPERSEDED (owner decision):** Python is rejected. The stack is Ruby on Rails 8 + Hotwire + Postgres with a versioned JSON API for native clients (see `docs/02-architecture.md`). Keep this file for the sandbox findings only (rubygems.org and hex.pm are blocked in the cloud sandbox; Docker has no daemon; Postgres cannot run as root). Its FastAPI recommendation and comparison are void.

# Stack options (Mode A)

Input: `docs/00-brief.md` (decisions final). Date of check: 2026-10-15.

## Recommendation (bottom line)

**Python 3.13 + FastAPI + SQLAlchemy 2 + Alembic + Postgres, with a Vite + React + TypeScript PWA client generated against the FastAPI OpenAPI schema. Single Docker image (FastAPI serves the built SPA).**

It is the only candidate that is fully buildable AND testable in this sandbox, gives OpenAPI for free (the mobile requirement), and has the best tooling for the riskiest part of the product: the deterministic German inflection engine (pytest + Hypothesis property tests). The cost is that it is not Ruby; the product owner has said he is open, and the codebase is small enough that Python is readable to a Ruby developer.

## Sandbox facts (verified with Bash, not assumed)

| Item | Result |
|---|---|
| Python 3.13.16, pip | present; PyPI reachable (HTTP 200) |
| Node 22.22 / npm 10.9 | present; npm registry reachable (200) |
| Ruby 3.3.6, bundler 4.0.18 | present, **but rubygems.org returns 403 through the proxy** (`gem search -r` and curl both fail). No rails/rspec/pg/puma gems installed. Rails cannot be installed or run here. |
| Elixir / mix | **not installed** |
| Rust 1.97 / cargo | present (crates.io not tested) |
| Postgres | client 16.15 and server binaries in `/usr/lib/postgresql/16/bin` (initdb, postgres, pg_ctl). Sandbox user is root; Postgres refuses to run as root, so tests need a non-root user (`su postgres`) or a throwaway user. Not yet run end to end; the architect/engineer should smoke-test this first. |
| Docker CLI 29.8 | CLI only, **no daemon** (`docker.sock` missing). Dockerfile and compose can be written but not built or run here. |
| SQLite 3.45 (lib), Redis 7.0.15 server | present (Redis not needed) |
| Machine | 2 cores, 8 GB RAM |

Consequence: only the Python and Node stacks can be installed, run and tested here. A Rails or Phoenix choice would mean writing code that nobody can execute in this environment, which violates "never claim something works without running it".

## Requirements that drive the choice

1. API-first JSON, `/api/v1`, OpenAPI document, cookie guest identity plus bearer tokens, email+password, guest-to-account merge.
2. Deterministic German inflection engine (articles, pronouns, noun endings, adjective declension, n-Deklination, umlaut/ß variants, edit-distance checks). This is pure logic with many tables and exceptions: needs table-driven unit tests, property tests, and golden files.
3. Background top-up job (LLM generation within a daily budget), validation pipeline with second LLM pass, dedup/similarity.
4. Claude API client, mockable offline.
5. Weakness model with decay and spaced repetition, leaderboards (global, per-topic, weekly, invite groups): relational queries, windowed aggregates.
6. PWA client, 360px, keyboard-first.
7. One container on Fly.io/Render, managed Postgres in prod, SQLite or Postgres in dev through the same ORM.
8. Small team, boring tools.

## Candidates

### A. Python: FastAPI + SQLAlchemy 2 + Vite/React PWA (recommended)

Versions (PyPI/npm, checked today): FastAPI 0.143.2, SQLAlchemy 2.1.4, Alembic 1.20.0, Pydantic 2.14.1, pytest 9.1.1, Hypothesis 6.169.4, Schemathesis 4.31.1, anthropic SDK 1.14.0, psycopg 3.3.6, pwdlib 0.3.1 / argon2-cffi 25.1.0, Vite 8.3.4, React 19.3.1, vite-plugin-pwa 2.0.0, openapi-typescript 7.13.0, Vitest 5.0.5, TypeScript 7.0.2. (Svelte 5.57.2 would also work; React chosen for ecosystem and a cheaper path to React Native later.)

- OpenAPI is generated from the code (Pydantic models), so the contract cannot drift. `openapi-typescript` generates client types; Schemathesis fuzzes the API against the schema.
- Inflection engine: plain Python package with no framework dependency, tested with pytest parametrization and Hypothesis (e.g. "deklination of every lemma x case x gender x number never yields an empty form", round-trip with the answer checker).
- Background top-up: no queue needed for MVP. A scheduled in-process task (or a second process in the same container started by the entrypoint) reads the budget from Postgres. Revisit a real queue only if scale demands it.
- Dev DB: SQLite via SQLAlchemy for fast tests, Postgres for integration tests and prod (same Alembic migrations; avoid Postgres-only types or gate them).
- Weak points: two languages (Python + TS) and no shared types except via generated client; async SQLAlchemy has footguns, so use sync SQLAlchemy with a threadpool (FastAPI default) for the MVP; no batteries-included auth (small code: cookie session + bearer tokens, argon2).

### B. Ruby: Rails 8.1 API + React (or Hotwire) PWA

Rails 8.1.x is current (8.1.3 released 2026-03-24 per rubyonrails.org; patch releases may be newer). Rails 8 brings Solid Queue, Solid Cache, built-in authentication generator, Kamal; `has_secure_password`, strong migrations, excellent fit for background jobs and CRUD.

- Strengths: product owner productivity, jobs and auth out of the box, mature testing (Minitest/RSpec), one deployable app.
- Weaknesses here: **cannot be built or tested in this sandbox** (rubygems.org blocked, 403). OpenAPI is not native (rswag/committee add-ons, spec written by hand or from request specs), so API-first contract drift is a real risk. Hotwire is the wrong pick given the mobile requirement (HTML over the wire does not serve a native app); Rails API + React is a fine pairing but loses most of the "one app" advantage. Property testing in Ruby (rantly) is weaker than Hypothesis.
- Verdict: best fit for the owner's skills, worst fit for the environment. Choose it only if the build can move to an environment with rubygems access; otherwise reject.

### C. Node/TypeScript: Hono or Fastify + Drizzle + Vite/React, shared types

Versions: Hono 4.13.13, Vite 8.3.4, React 19.3.1, fast-check 4.10.2, Vitest 5.0.5, TypeScript 7.0.2, Drizzle ORM 0.45.4 (checked via npm).

- Strengths: one language end to end, shared types and shared validation (zod) between server and client; the inflection engine could even run in the browser for instant checking. Buildable and testable here.
- Weaknesses: OpenAPI generation requires extra libraries (zod-openapi / fastify swagger) and is less standard than FastAPI's; ORM and migration story (Drizzle) is younger than SQLAlchemy/Alembic; fast-check is good but Hypothesis is stronger; the best ecosystem for grammar or NLP checks (e.g. spaCy, `de` morphology tools for the optional parser check in the brief) is Python, not Node.
- Verdict: credible runner-up. Pick this if the team wants one language more than the best NLP/test tooling.

### Phoenix LiveView (considered, rejected)

Phoenix 1.8.5 is current (hex.pm). Excellent for realtime and background work (Oban), but: Elixir is not installed here and cannot be assumed installable; LiveView is server-rendered and does not give a mobile-ready JSON API for free; a Ruby developer would face a new language and OTP. Realtime is not a requirement (leaderboards can poll). Rejected without a table row.

## Comparison

Scale: 5 = best fit.

| Criterion | A. FastAPI + React | B. Rails API + React | C. Node/TS + React |
|---|---|---|---|
| Buildable and testable in this sandbox | 5 | 1 (gems blocked) | 5 |
| API-first, OpenAPI native | 5 | 2 | 3 |
| Deterministic inflection + property testing | 5 (Hypothesis) | 3 | 4 (fast-check) |
| NLP / morphology check ecosystem (brief: "where feasible") | 5 | 2 | 2 |
| Background job + LLM budget | 4 (simple, in-process) | 5 (Solid Queue) | 4 |
| Auth (cookie + bearer, merge guest) | 3 (hand-rolled, small) | 4 (generator) | 3 |
| Product owner skills (Ruby) | 2 | 5 | 2 |
| Single-container deploy | 5 | 5 | 5 |
| Mobile later without backend change | 5 | 4 | 5 |
| Shared types front/back | 4 (generated) | 3 | 5 |
| Boringness / maturity | 5 | 5 | 4 |

## Why A over the Ruby preference

The product owner likes Ruby but is open. The decisive facts are environmental and structural, not taste: Rails cannot be installed here, OpenAPI is a hard requirement that FastAPI satisfies by construction, and the highest-risk component (answer-key correctness) benefits most from Hypothesis and the Python NLP ecosystem. Ruby familiarity is partly offset by keeping the Python backend small, typed and conventional.

## Notes and risks for Mode B

- Smoke-test Postgres in the sandbox first (non-root user, `initdb` into a temp dir) so integration tests can run against it; fall back to SQLite for unit tests and keep migrations portable.
- No Docker daemon: the Dockerfile and `docker-compose.yml` will be written but unverified here. Say so in the QA report; verify the app via `uvicorn` plus built SPA instead.
- Mock LLM generator must live behind an interface from day one so tests run with no `ANTHROPIC_API_KEY`.
- Pin exact versions in lockfiles (`uv.lock` or `requirements.txt` with hashes, `package-lock.json`).
- Version numbers above come from PyPI/npm queries made on 2026-10-15; Rails and Phoenix versions come from web search results (rubyonrails.org, hex.pm) because rubygems is unreachable.

Sources: [Rails 8.0.5 and 8.1.3 release](https://rubyonrails.org/2026/3/24/Rails-Versions-8-0-5-and-8-1-3-have-been-released), [phx_new 1.8.5](https://hex.pm/packages/phx_new/1.8.5), PyPI and npm registries (queried via pip/npm).
