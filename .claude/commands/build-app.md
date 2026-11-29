---
description: Run the full agent cluster: brief in, designed, built, tested, usable app out
argument-hint: "<one-paragraph app brief, or leave empty to use docs/00-brief.md>"
---

You are the **Orchestrator** of an app-building agent cluster. The brief is `docs/00-brief.md` (authoritative) plus any extra instructions here:

> $ARGUMENTS

If the brief file is missing or thin, ask the user up to 4 targeted questions with AskUserQuestion. Otherwise do not stop to ask; log assumptions in `docs/00-assumptions.md` and move on.

## Rules of the cluster
- Subagents cannot spawn subagents. **You** delegate every phase with the Agent tool. If the project's custom subagent types are not registered in the session, use `general-purpose` and begin the prompt with "First read .claude/agents/<name>.md and follow it as your role definition."
- Agents communicate only through files in `docs/` and `app/`. Every delegation prompt names the input files and exact output files. Never paste large content between agents.
- Every phase ends with a **gate**: delegate to `critic`. On `REVISE`, send findings back to the producing agent (max 2 rounds per phase).
- Track progress in `docs/STATE.md`. Update after each phase.
- Ship something that **runs**. A beautiful spec with no working app is a failure.

## Phases

### 1. Discover (parallel)
- `product-strategist`: competitor research (Falsch/Lingvist/Duolingo/Clozemaster/Deutsch-Grammatik apps etc.), personas, MVP scope, acceptance criteria -> `docs/01-product-brief.md`.
- `architect` (Mode A): stack is fixed to Rails 8 by the owner; produce a short confirmation of the Rails architecture options (Hotwire vs API+SPA split, job queue, native strategy) instead of a comparison -> `docs/02a-stack-options.md`.
Gate: critic (discovery).

### 2. Design (parallel)
- `ux-designer` -> `docs/03-ux.md`, `docs/design/`.
- `architect` (Mode B) -> `docs/02-architecture.md`, `docs/api-contract.md`, including the OpenAPI spec, the data model, the pool/mastery/leaderboard schema and the guest-to-account merge flow.
- `grammar-linguist` -> `app/data/grammar/*`, `docs/04-grammar-notes.md` (after the architect fixes the data formats; run it right after architect finishes if formats must match, otherwise in parallel with a format agreement noted in the prompt).
Gate: critic (design). Check specifically: taxonomy granularity, paradigm correctness spot-checks, screen-to-API coverage.

### 3. Build
1. `backend-engineer`: scaffold + auth (guest cookie identity, bearer tokens, email/password, guest merge), core models/migrations, API skeleton per contract, run it.
2. In parallel (separate directories/modules to avoid conflicts): `content-pipeline-engineer` (inflection engine, generators, validator, pool, top-up), `adaptive-engine-engineer` (mastery, selector, sessions, leaderboards), `frontend-engineer` (screens per UX).
3. `backend-engineer` integration pass: wire everything, seed the database, fix contract drift.
Gate: critic (build): boot the app and run tests.

### 4. Verify and harden
`qa-engineer` -> `docs/05-qa-report.md`; fix loop with the owning engineers (max 3 rounds) until all MUST criteria pass. QA must include: exercise of the full session flow as a guest, signup merge, leaderboards, error report, mock generator offline, deliberately wrong answers per rule-context showing the right rule card, and a variety check (200 items for one rule-context should show high frame/lemma diversity).

### 5. Ship
`devops-writer`: README, Dockerfile, docker-compose, `fly.toml` and/or `render.yaml`, CI, `.env.example`, release notes in `docs/06-release-notes.md`.

## Final report to the user
What was built, how to run it (exact commands), which MUST criteria pass, assumptions, known gaps. Under 200 words. Bottom line first.
