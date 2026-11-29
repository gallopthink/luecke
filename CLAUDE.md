# App design cluster

This repo holds a cluster of Claude Code subagents that take an app brief and produce a designed, built, tested app.

- Run `/build-app "<brief>"` to start. The main session acts as orchestrator.
- Agents live in `.claude/agents/`. They share state only through `docs/` and the Rails app at the **repo root** (`app/`, `lib/`, `data/grammar/`, `config/`, `test/` are Rails directories of the app itself).
- Pipeline: discover -> design -> build -> verify -> ship, with a `critic` gate after each of the first three phases.
- Output docs: `docs/00-assumptions.md`, `01-product-brief.md`, `02a-stack-options.md`, `02-architecture.md`, `api-contract.md`, `03-ux.md`, `design/`, `05-qa-report.md`, `06-release-notes.md`, `STATE.md`. The app itself (Ruby on Rails 8.1) lives at the repo root, not in an `app/` subfolder; grammar data is in `data/grammar/`; design-gate decisions are in `docs/08-design-gate-decisions.md`.

## Conventions
- Direct, evidence-grounded, bottom-line-first writing. Cite sources for research claims.
- Never claim something works without running it.
- Keep scope small: a working MVP beats a large broken app.
- Subagents can't spawn subagents; only the orchestrator delegates.
