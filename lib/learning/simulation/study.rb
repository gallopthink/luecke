module Learning
  module Simulation
    # The three proofs behind the product promise, run against the shipped selector (docs/07-adaptive-engine.md):
    #   (a) weak rule-contexts are drilled more           -> weak_spots
    #   (b) difficulty advances when mastered              -> advancement
    #   (c) the estimate converges on the true level       -> convergence
    # Each method returns plain numbers so the automated test can assert tolerances and the rake task can print a report.
    class Study
      LEVELS = Catalog::LEVELS

      attr_reader :catalog, :pool, :params

      def initialize(catalog: Catalog.from_taxonomy_file(File.expand_path("../../../data/grammar/taxonomy.yaml", __dir__)),
                     params: Params.default, per_rc: 40)
        @catalog = catalog
        @params = params
        @pool = PoolBuilder.build(catalog, per_rc: per_rc, seed: 11)
      end

      # (a) A learner at `true_level` with 3 weak rule-contexts (at or below that level). Static weakness (never improves)
      # shows how strongly the selector concentrates; a learning learner shows that the focus follows the progress.
      def weak_spots(seeds: 8, sessions: 30, true_level: "B1", weak_tau: nil, growth_tau: 10.0)
        runs = seeds.times.map do |seed|
          weak = pick_weak(true_level, seed)
          res = play(Learner.new(catalog: @catalog, true_level: true_level, weak_codes: weak, weak_tau: weak_tau, growth_tau: growth_tau,
                                 rng: Random.new(seed + 1000)), sessions: sessions, seed: seed)
          counts = res.items.group_by(&:rc_code).transform_values(&:size)
          practised = counts.keys
          others = practised - weak
          half = sessions / 2
          early = res.items.select { |i| i.session < sessions / 3 }
          late = res.items.select { |i| i.session >= sessions - (sessions / 3) }
          {
            weak_mean: mean(weak.map { |c| counts.fetch(c, 0) }),
            other_mean: mean(others.map { |c| counts[c] }),
            weak_share: weak.sum { |c| counts.fetch(c, 0) }.fdiv(res.items.size),
            weak_share_of_drill: share(res.items.select { |i| i.kind == "drill" }) { |i| weak.include?(i.rc_code) },
            weak_share_early: share(early) { |i| weak.include?(i.rc_code) },
            weak_share_late: share(late) { |i| weak.include?(i.rc_code) },
            half: half
          }
        end
        summarize(runs).merge(ratio: mean(runs.map { |r| r[:weak_mean] }) / mean(runs.map { |r| r[:other_mean] }))
      end

      # (b) Strong learners: the CEFR level of what they are served rises, tiers climb on mastered rule-contexts and the
      # estimated level follows.
      def advancement(seeds: 8, sessions: 40, start_level: "A1", growth_tau: 8.0)
        runs = seeds.times.map do |seed|
          res = play(Learner.new(catalog: @catalog, true_level: start_level, growth_tau: growth_tau, rng: Random.new(seed + 2000)),
                     sessions: sessions, seed: seed)
          items = res.items.reject { |i| i.kind == "placement" }
          early = items.select { |i| i.session < 8 && i.kind == "frontier" }
          late = items.select { |i| i.session >= sessions - 8 && i.kind == "frontier" }
          secure = tier_gain(res.items)
          at = ->(n) { Catalog.level_index(res.estimates[(n * 10) - 1][1]) }
          {
            level_s5: at.call(5), level_s10: at.call(10), level_s20: at.call(20), level_s40: at.call(sessions),
            frontier_cefr_early: mean(early.map { |i| Catalog.level_index(i.cefr) }), frontier_cefr_late: mean(late.map { |i| Catalog.level_index(i.cefr) }),
            tier_early: mean(items.select { |i| i.session < 8 }.map(&:tier)), tier_late: mean(items.select { |i| i.session >= sessions - 8 }.map(&:tier)),
            tier_gain: secure[:mean_gain], tier_gain_share: secure[:share_up]
          }
        end
        summarize(runs)
      end

      # (c) For every true level: the level estimate after 20, 50, 100 and 200 attempts, over several seeds.
      def convergence(seeds: 10, checkpoints: [ 20, 50, 100, 200 ], levels: LEVELS)
        sessions = (checkpoints.max / 10.0).ceil
        table = levels.to_h do |lvl|
          true_index = Catalog.level_index(lvl)
          per_seed = seeds.times.map do |seed|
            res = play(Learner.new(catalog: @catalog, true_level: lvl, rng: Random.new(seed + 3000)), sessions: sessions, seed: seed)
            checkpoints.to_h { |n| [ n, Catalog.level_index(res.estimates[n - 1][1]) ] }
          end
          stats = checkpoints.to_h do |n|
            errors = per_seed.map { |h| h[n] - true_index }
            [ n, { exact: errors.count(&:zero?).fdiv(seeds), within_one: errors.count { |e| e.abs <= 1 }.fdiv(seeds), mean_abs_error: mean(errors.map(&:abs)),
                   bias: mean(errors) } ]
          end
          [ lvl, stats ]
        end
        overall = checkpoints.to_h do |n|
          rows = table.values.map { |s| s[n] }
          [ n, { exact: mean(rows.map { |r| r[:exact] }), within_one: mean(rows.map { |r| r[:within_one] }), mean_abs_error: mean(rows.map { |r| r[:mean_abs_error] }) } ]
        end
        { by_level: table, overall: overall, seeds: seeds }
      end

      # Mix, variety and fallback statistics of a typical learner (documentation numbers, AC-16, AC-20, AC-23).
      def profile(seeds: 5, sessions: 30, true_level: "B1")
        runs = seeds.times.map do |seed|
          weak = pick_weak(true_level, seed)
          res = play(Learner.new(catalog: @catalog, true_level: true_level, weak_codes: weak, weak_tau: 25.0, growth_tau: 10.0, rng: Random.new(seed + 4000)), sessions: sessions, seed: seed)
          items = res.items.reject { |i| i.kind == "placement" }
          total = items.size.to_f
          {
            drill: items.count { |i| i.kind == "drill" } / total, frontier: items.count { |i| i.kind == "frontier" } / total,
            review: items.count { |i| i.kind == "review" } / total,
            fallback: items.count(&:fallback) / total, relaxed: items.count { |i| i.relaxed.any? } / total,
            accuracy: items.count(&:correct) / total
          }
        end
        summarize(runs)
      end

      # AC-15/16 without day gaps (D-3): a learner with one engineered weak RC plays `sessions` sessions `gap_seconds` apart
      # (default 10 minutes, so nothing becomes due). Returns per-session counts of weak-RC drill items, the drill slot
      # count and the overall kind mix.
      def back_to_back(seeds: 4, sessions: 12, gap_seconds: 600, weak_p: 0.3, level: "B1")
        start = Time.utc(2026, 1, 5, 9)
        runs = seeds.times.map do |seed|
          weak = @catalog.select { |i| i.cefr_index <= 1 }.group_by(&:rule_code).values.map(&:first).sample(1, random: Random.new(seed + 5)).first.code
          secure = @catalog.select { |i| i.cefr_index <= Catalog.level_index(level) && i.code != weak }.first(12).map(&:code)
          states = secure.to_h do |c|
            [ c, Mastery::State.new(succ: 12.0, fail: 1.0, n: 13, n_correct: 12, stability: 60.0, last_seen_at: start - 3600,
                                    due_at: start + (30 * 86_400), recent: "11111", tier: 3, consecutive_correct: 9) ]
          end
          states[weak] = Mastery::State.new(succ: 0.5, fail: 7.0, n: 9, n_correct: 1, stability: 4.0, last_seen_at: start - 3600,
                                            due_at: start - 1800, recent: "00100", tier: 1, consecutive_correct: 0)
          initial = LearnerState.new(catalog: @catalog, states: states, level: level, attempts_count: 60, results: [], served_ids: Set.new,
                                     recent_served: [], excluded_ids: Set.new, now: start)
          learner = Learner.new(catalog: @catalog, true_level: level, weak_codes: [ weak ], weak_p: weak_p, known_p: 0.9, rng: Random.new(seed + 77))
          res = Runner.new(learner: learner, catalog: @catalog, pool: @pool, params: @params, seed: seed + 900, start: start, session_gap: gap_seconds)
                      .run(sessions: sessions, initial_state: initial)
          per = res.items.group_by(&:session).sort.map do |_s, rows|
            drills = rows.select { |i| i.kind == "drill" }
            { weak: drills.count { |i| i.rc_code == weak }, focus: drills.count(&:focus_hit), drill: drills.size, kinds: rows.map(&:kind).tally }
          end
          final = res.state.estimator(@params).effective(weak, res.state.now)
          { per_session: per, weak: weak, final_weak_effective: final, items: res.items.size, kinds: res.items.map(&:kind).tally }
        end
        { runs: runs, seeds: seeds }
      end

      # (e) The sweet spot (Learning::Challenge): a learner who forgets (MemoryLearner) plays two rounds a day for `days` days. Returns the share
      # of right answers, the share of rounds under 70 % (frustrating), and what they know a week after the last round: the mean P(correct)
      # over every rule-context in reach and the number they get right with P >= 0.85 ("solid").
      def sweet_spot(seeds: 4, days: 30, true_level: "B1", start_p: 0.7)
        runs = seeds.times.map do |seed|
          weak = @catalog.select { |i| i.cefr_index <= Catalog.level_index(true_level) }.map(&:code).sample(4, random: Random.new(seed))
          learner = MemoryLearner.new(catalog: @catalog, true_level: true_level, weak_codes: weak, start_p: start_p, rng: Random.new(seed + 6000))
          res = Runner.new(learner: learner, catalog: @catalog, pool: @pool, params: @params, seed: seed + 600, session_gap: DAY / 2).run(sessions: days * 2)
          items = res.items.reject { |i| i.kind == "placement" }
          rounds = items.group_by(&:session).values.map { |r| r.count(&:correct).fdiv(r.size) }
          test_at = res.state.now + (7 * DAY)
          reach = @catalog.select { |i| i.cefr_index <= Catalog.level_index(true_level) + 1 }.map(&:code)
          knowledge = reach.map { |c| learner.p_correct(c, test_at) }
          { accuracy: share(items, &:correct), frustrating_rounds: rounds.count { |a| a < 0.7 }.fdiv(rounds.size),
            knowledge_week_later: mean(knowledge), solid_week_later: knowledge.count { |p| p >= 0.85 }.to_f }
        end
        summarize(runs)
      end

      DAY = 86_400.0

      private

      def play(learner, sessions:, seed:)
        Runner.new(learner: learner, catalog: @catalog, pool: @pool, params: @params, seed: seed + 500).run(sessions: sessions)
      end

      # Three weak RCs at or below `level`, in different rules, deterministic per seed. Learners meet them only after the
      # placement ramp, so choose RCs from the lower half of the taxonomy that placement will reach.
      def pick_weak(level, seed)
        limit = [ Catalog.level_index(level), 2 ].min
        pool = @catalog.select { |i| i.cefr_index <= limit }.group_by(&:rule_code).values.map(&:first)
        pool.sample(3, random: Random.new(seed * 31 + 7)).map(&:code)
      end

      # For RCs practised >= 6 times: tier of the last served item minus the tier of the first (only RCs that ended secure/good).
      def tier_gain(items)
        gains = items.group_by(&:rc_code).filter_map do |_code, list|
          next if list.size < 6 || list.last(4).count(&:correct) < 3

          list.last.tier - list.first.tier
        end
        { mean_gain: mean(gains), share_up: gains.empty? ? 0.0 : gains.count(&:positive?).fdiv(gains.size) }
      end

      def share(list, &block) = list.empty? ? 0.0 : list.count(&block).fdiv(list.size)

      def mean(values) = values.empty? ? 0.0 : values.sum.to_f / values.size

      def summarize(runs)
        runs.first.keys.to_h { |k| [ k, mean(runs.map { |r| r[k] }) ] }.merge(runs: runs.size)
      end
    end
  end
end
