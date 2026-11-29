# STATE (orchestrator log)

- Discovery: done (gate round 1 fixed).
- Design: done (gate round 1 + 2; no blockers; M1-M4 fixed). Docs in docs/, data in data/grammar/.
- Build environment: CLOUD sandbox (Ruby 3.3.6, Rails 8.1.4, rubygems reachable, Chromium available). The Mac was unreachable (user away ~3 days); deliver to ~/code/lucke later via zip + device_commit_files.
- Owner decisions: see docs/08-design-gate-decisions.md and docs/00-brief.md.
- Build order: docs/02-architecture.md section 10. Run commands with: export PATH=/opt/rbenv/versions/3.3.6/bin:$PATH

## 2026-10-17 checkpoint
- Merged wt-adaptive (learning engine, leaderboards, groups, simulation) and wt-frontend (all screens, PWA, previews) into master. Merged suite: 493 runs, 0 failures, 0 skips.
- NOT built yet: content pipeline (Grammar::Inflector, AnswerChecker, NumberCue, SeedLoader, Mock generator, validators, Claude generator, TopUp, FeedbackNote) - agent run was interrupted by the user. Branch wt-content is empty (baseline).
- NOT built yet: controller integration (wire HTML + /api/v1 controllers to services), QA, release docs.
- Paused at user request to protect plan usage. Resume order: content pipeline -> integration -> QA -> ship.


## Integration pass
All 501 stubs replaced; HTML and API share Learning::Play, Content::Exercises, Reports::*, Leaderboards::*, Groups::*. 707 tests green, real-browser run and axe clean. See docs/05-qa-notes-integration.md.

## QA follow-up (adaptive/backend lane)
D-1, D-2, D-3, D-4, D-5, D-6, D-11, AC-60, double-submit, rate-limit flake, StateLoader cap, production safety and the report-policy tweak are fixed with regression tests
(see docs/05-qa-notes-integration.md). Full suite green on SQLite (3 consecutive runs) and on PostgreSQL 16. Left to the content lane: D-7, D-12, D-13, D-15; open: D-8 (frontend copy), D-10, D-14, D-16.

## Status 2026-10-18 (end of fix round 3)
- Master: all branches merged. 762 tests green (SQLite), rubocop clean, brakeman clean, validate_all.py 0 errors.
- QA round 2 (docs/05-qa-report-round2.md) said NOT YET on AC-30 (A1 notes vocabulary). Fixed afterwards: D-7 (0 violations in 1478 notes), D-4 (0/200 window violations), D-8, D-10, D-16, N-1, N-3. D-12 improved (about 4/40 unnatural by the fixer's count; mock is a dev/demo fallback only, off in production).
- NOT re-QA'd after fix round 3 (no third independent run, no critic gate on the build).
- Known gaps: 16 of 153 rule-contexts have <20 sentences in the mock pool (strong-adjective ones); leaderboard cache invalidation is per-process; Docker/Fly/Render/CI files written but never built or deployed; no real Claude generation run (no key); Postgres not re-run after fix round 3; native review of rule cards pending.
