# Adaptive engine (BUILD STEP 3)

Code: `lib/learning/**` (pure, no Rails), `app/services/learning/**` (DB adapters), `app/services/leaderboards/**`, `app/services/groups/**`.
Every parameter lives in `config/learning.yml`; `Learning::Params::DEFAULTS` mirrors it so the pure lib runs without Rails.

## 1. Mastery per rule-context (RC)

Evidence update on each graded outcome with weight `w` (1.0, or less for secondary tags):

    succ' = gamma * succ + w * [correct]        gamma = 0.92
    fail' = gamma * fail + w * [wrong]
    stability S: x2 on correct (cap 180 d), x0.5 on wrong (floor 0.5 d), initial 1.0
    due_at = last_seen + S * log2(1 / theta) days            theta = 0.85
    p_hat = (succ + k * p0) / (succ + fail + k)               k = 2
    effective = p_hat * (lambda + (1 - lambda) * 2^(-dt / S)) lambda = 0.6, dt = days since last_seen
    class: weak <= 0.35 < mid < 0.55 <= good < 0.75 <= secure

Hierarchical back-off for the prior `p0`: the pooled mean of the RC's siblings (same `parent_code`, own evidence excluded), shrunk with
`sibling_k = 2`, once the siblings hold at least 3 pseudo-observations. Otherwise 0.6 for RCs at or below the level estimate and 0.4 above.

Tier ladder (1..5, per RC): +1 when the last 5 results have at least 2 entries, accuracy >= 0.8 and the RC's own p_hat > 0.35;
-1 after 3 misses in the window; the window is cleared on every change. The ladder uses a fixed prior (0.6) so the fold is replay-safe.

`masteries` is a cache of the pure fold over `attempts` (ordered by answered_at, id). `Learning::MasteryRebuilder` recomputes it
(guest merge, admin rejection of a sentence); a test proves rebuild == incremental and idempotence.

## 2. Scheduler, plan, selector

* `Scheduler`: due when `now >= due_at`; priority = overdue factor (capped at 3.0).
* Plan per 10-slot round: 6 drill / 3 frontier / 1 review (max 2 review); slot 1 is a drill; at least one frontier when any exists;
  scarcity rules shift slots when a kind has no candidates. Placement rounds (first ~20 attempts) are all "placement".
* Weakest-RC guarantee: `ceil(5/6 * 6) = 5` drill picks go to a focus set of up to 3 weak RCs (weights 0.7/0.2/0.1); the focus
  is fixed at session start and the drill pool is due-based.
* Frontier: RCs at most 1 CEFR level above the level estimate, prerequisites at >= 0.6, fewer than 3 attempts.
* Exercise choice (hard filters, AC-19..21), relaxed in this order only when supply forces it: register (4th pick), domain (picks 2-3),
  head lemma (10 / 5 in session), frame in session, frame window (`min(15, frames_at_level - 1)` from `frame_coverage.yaml`).
  Frame exhaustion is reported as cause `:frame_exhausted` and does not trigger a pool top-up; true supply shortage does.
  Tier within +-1 of the RC's ladder tier (weak RCs capped, AC-18); the soft score favours a 40% work share and least-recent items.
* Report hooks: `Exclusions` hides reported exercises per user (cap 20/day), `Session.replace_item!` swaps an unanswered item for the same RC;
  a reporter's wrong attempt still counts for mastery.

## 2a. Challenge: the sweet spot of difficulty (default since 2026-11-29)

Problem measured on the dev database (1,535 attempts): 57 % right overall, 53 % in drill slots, most rounds 3-6 of 10. The fixed 6/3/1 plan
plus 5 trigger slots put 7-8 of 10 items on what the learner was weakest at, so a round was mostly failure.

Literature the design follows:
* About 85 % right is where learning is fastest (Wilson, Shenhav, Straccia & Cohen 2019, "The Eighty Five Percent Rule for optimal learning",
  Nature Communications); FSRS / Anki schedule reviews at a desired retention of about 0.9.
* Reviews pay most just before an item is forgotten (Cepeda et al. 2008, optimal gap 20-40 % of a one-week, 5-10 % of a one-year retention
  interval); the old Memrise ladder (about 4 h, 12 h, 1 d, 6 d, 12 d, 24 d, 48 d, 96 d, 180 d, reset after a miss) does the same.
* Memrise reviews ("watering") come first; new words ("planting") only once nothing is due. One new thing at a time.

Implementation (`Learning::Challenge`, `Plan.challenge_slots`, `TargetPicker#consolidate`, config `challenge.*`):
* A round has `hard` slots: `hard_base` (2) at the target accuracy (85 %), one more / fewer per 5 points above / below it over the last 20
  answers, clamped to 1..6. Hard slots go round robin to a weak rule-context (drill), a new one (frontier), a focus verb / preposition
  (trigger); a kind without supply passes its turn. One frontier slot per round always (progress never stops).
* Every other slot is `consolidate`: a just-missed rule-context (burst), then the DUE half-known ones (effective >= 0.6), most overdue first.
  Not-due ones only while the learner is under the target; otherwise the slot falls through to review, then new material.
  Stored as `review` in session_items.slot_kind.
* The round opens and closes with an easy slot; hard slots are spread so two never follow each other.
* Focus words come in a form whose rule the learner half knows (the word is the only new thing).
* `challenge.enabled: false` restores the fixed 6/3/1 plan (AC-15/16/17 tests run in that mode).

Simulation (`Study#sweet_spot`, `Simulation::MemoryLearner`: a learner who forgets, FSRS-like), 30 days x 2 rounds, 5 seeds each:

| learner | accuracy old -> new | rounds under 70 % | knowledge one week later | rules solid (P >= 0.85) one week later |
|---|---|---|---|---|
| A2, 0.75 start | 0.68 -> 0.82 | 41 % -> 10 % | 0.62 -> 0.65 | 20 -> 45 |
| B1, 0.70 start | 0.76 -> 0.82 | 20 % -> 9 % | 0.72 -> 0.73 | 28 -> 47 |
| B1, 0.55 start | 0.72 -> 0.79 | 28 % -> 15 % | 0.59 -> 0.62 | 6 -> 29 |

Cost: fewer different rule-contexts met in the same time (about 112-125 -> 92-103), and against the old never-forgetting learner the level
estimate climbs more slowly (it overshot before: 3.4 for a true B1 against 2.6 now).

## 3. Placement and level estimate

Ramp: 2 correct in a row = up one level, 2 misses in the last 3 = down. Estimate = highest level whose mean (weight `min(n,3)` per RC,
neutral prior 0.5, p_hat based) is >= 0.65 with every lower level >= 0.6. Marked reliable from 20 attempts. The estimate is refreshed
after every attempt (`Placement.refresh!`).

## 4. Points

Band by CEFR 1/1/2/2/3; eszett bonus +1 only when the correct ß is typed in every ß-bearing expected token (none for
transliterated, ae/oe/ue or wrong answers). One `points_events` row per correct attempt plus `points_event_topics` rows; the week key is the
ISO week in Europe/Berlin, written at insert (no reset job).

## 5. Session, attempts, merge

`Learning::Session.start/current/next_item/submit/recap/abandon/replace_item!`: 10 slots bound lazily, resumable 7 days (older sessions are
abandoned, attempts stay), unlimited "continue", recap frozen at completion. `RecordAttempt` is one transaction and idempotent on
`(user, client_attempt_id)`. The guest merge (`Accounts::MergeGuest`, unchanged) calls `MasteryRebuilder` for the touched RCs.

## 6. Leaderboards and groups

Scopes global / topic / group; periods week (Berlin ISO) / all. Order: points desc, last scoring event asc, user id asc; competition ranks;
top 50 cut on that order; `me` carries the real rank when outside the cut; cached 30 s per (scope, key, period, week, limit).
Only users with a display name and > 0 points appear. Group boards are member-only (404 otherwise). Groups: Crockford base32 invite codes,
30-day expiry, rotate, kick, leave (owner succession, last member archives), preview shows name and member count only.

## 7. Deviations and decisions

* Level estimate uses p_hat (no retention decay) and a neutral prior; with the level-dependent prior it was circular, with retention it deflated after breaks.
* Each RC weighs at most 3 in the level mean so heavy drilling of one RC cannot swamp the estimate.
* Drill pool is due-based plus the focus set (AC-17); focus is sticky for the session.
* Locked display names: the docs are ambiguous, the default shows them (`leaderboards.hide_locked_names: false`); flip the flag to hide.
* No extra anti-abuse rule on points beyond the architecture's.

## 8. Simulation report

`bin/rails learning:simulate SEEDS=6` (about 3 minutes); the automated test `test/lib/learning/simulation_test.rb` runs a smaller version with fixed seeds.
Synthetic learner: P(correct) = 0.92 for RCs at or below the true level, 0.5 one level above, 0.2 further, 0.25 for weak RCs, minus 0.03 per tier above 1.
Pool: the real taxonomy, 40 exercises per RC. Results below are 6 seeds.

(a) Weak RCs (3 static weak RCs, B1 learner, 30 sessions): weak RCs average 16.4 attempts against 3.6 for others (ratio 4.5). Their share of
attempts rises from 5.7% in the first 15 sessions to 28.5% in the last 15, because they must first be discovered through placement and drilling.
Share of drill picks on weak RCs overall: 27%. A learner who improves on the weak RCs (tau 12) correctly stops being drilled (ratio 1.24).
Test tolerance: ratio >= 2.0, late share > early share.

(b) Advancement (A1 start, practice gain tau 8, 40 sessions): level estimate index 0.17 after 5 sessions, 0.83 after 10, 1.67 after 40 (A1=0);
mean CEFR index of frontier items 0.20 early to 1.19 late; mean tier 1.12 to 1.51. Test tolerance: +1 level, +0.5 frontier CEFR, rising tier.

(c) Convergence (true level A1..C1, 6 seeds each), level estimate vs. truth:

| Attempts | Exact | Within 1 level | Mean abs error (levels) |
|---|---|---|---|
| 20 | 0.70 | 0.80 | 0.70 |
| 50 | 0.90 | 1.00 | 0.10 |
| 100 | 0.80 | 1.00 | 0.20 |
| 200 | 0.83 | 1.00 | 0.17 |

Test tolerance (A2-B2, 3 seeds): within 1 level >= 0.9 and MAE <= 0.4 at 100 attempts; within 1 >= 0.6 at 20.

Mix for a B1 learner (6 runs): drill 61%, frontier 30%, review 9%, fallback 0%, relaxed filters 2%, accuracy 76%.

## 9. Tunable parameters

All keys in `config/learning.yml`; the most influential: `gamma`, `lambda`, `theta`, `stability.*`, `thresholds.*`, `prior.*`, `tier.*`,
`selector.focus_size`, `selector.drill_weights`, `selector.level_cap`, `placement.*`, `variety.*`.

## 10. Open issues

* `Content::*` adapters (`ContentGrader`, `ChipOrder`, `TopUp`) are written against the architecture's interfaces and not yet exercised with the real classes.
* `Accounts::MergeGuest#merge_profile` may overwrite the refreshed level estimate with a stale object.
* `RuleCardRefs` summary text is a placeholder.
* An RC without supply can block its dependants as frontier (prerequisite deadlock); needs content coverage.
