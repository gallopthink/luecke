module Learning
  module Simulation
    # Plays a Learner against the shipped selection code (Selection + Mastery + Estimator) with an in-memory pool.
    # Each served item is logged; sessions are `session_gap` seconds apart.
    class Runner
      Item = Data.define(:session, :position, :kind, :planned_kind, :rc_code, :focus_hit, :tier, :correct, :cefr, :fallback, :relaxed)
      Result = Data.define(:items, :state, :estimates, :plans)

      DAY = 86_400.0

      def initialize(learner:, catalog:, pool:, params: Params.default, seed: 1, start: Time.utc(2026, 1, 5, 9), session_gap: DAY)
        @learner = learner
        @catalog = catalog
        @pool = pool
        @params = params
        @rng = Random.new(seed)
        @now = start
        @gap = session_gap
      end

      # Returns Result; `estimates` holds [attempts_count, level, score] after every attempt.
      def run(sessions:, initial_state: nil)
        state = initial_state || LearnerState.new(catalog: @catalog, states: {}, level: nil, attempts_count: 0, results: [], served_ids: Set.new,
                                 recent_served: [], excluded_ids: Set.new, now: @now)
        items = []
        estimates = []
        plans = []
        sessions.times do |s|
          state = state.with(now: @now)
          plan = Selection.plan_session(state: state, rng: @rng, params: @params)
          plans << plan
          drill_total = plan[:slots].count("drill")
          served = []
          plan[:slots].each_with_index do |kind, pos|
            ctx = SessionContext.new(key: s, items: served, focus: plan[:focus], drill_total: drill_total)
            pick = Selection.pick(state: state, kind: kind, session: ctx, pool: @pool, rng: @rng, params: @params)
            break unless pick

            state = Selection.record_served(state, pick)
            served << state.recent_served.first
            at = @now + (pos * 30)
            # a learner that forgets (MemoryLearner) needs the moment of the answer
            ok = @learner.respond_to?(:answer_at) ? @learner.answer_at(pick.rc_code, at) : @learner.answer(pick.rc_code, pick.tier)
            outcomes = pick.candidate.rc_codes.map { |c| { rc_code: c, correct: ok, weight: 1.0 } }
            state = Selection.apply_outcomes(state, outcomes, at: at, params: @params)
            est = state.estimator(@params).level_estimate(at, attempts: state.attempts_count)
            estimates << [ state.attempts_count, est.level, est.score ]
            items << Item.new(session: s, position: pos + 1, kind: pick.slot_kind, planned_kind: kind, rc_code: pick.rc_code,
                              focus_hit: plan[:focus].include?(pick.rc_code), tier: pick.tier, correct: ok,
                              cefr: @catalog.fetch(pick.rc_code).cefr, fallback: pick.fallback, relaxed: pick.relaxed)
          end
          @now += @gap
        end
        Result.new(items: items, state: state, estimates: estimates, plans: plans)
      end
    end
  end
end
