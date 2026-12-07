
module Learning
  # Evidence and decay maths of docs/02-architecture.md 6.2. Pure and replay-safe: the state of a (learner, rule-context)
  # pair is a fold of `update` over the attempts in chronological order, nothing else.
  #
  #   succ' = gamma*succ + w*[correct]       fail' = gamma*fail + w*[wrong]
  #   S'    = correct ? min(S*2, 180) : max(0.5, S/2)      (stability, days)
  #   due   = last_seen + S' * log2(1/theta)
  #   p_hat = (succ + k*p0) / (succ + fail + k)
  #   effective(at) = p_hat * (lambda + (1-lambda) * 2^(-days_since_seen / S))
  module Mastery
    SECONDS_PER_DAY = 86_400.0

    State = Data.define(:succ, :fail, :n, :n_correct, :stability, :last_seen_at, :due_at, :recent, :tier, :consecutive_correct) do
      def attempts = n

      # The decayed pseudo-count of observations (used as "evidence" weight).
      def evidence = succ + fail
    end

    module_function

    def initial(params = Params.default)
      State.new(succ: 0.0, fail: 0.0, n: 0, n_correct: 0, stability: params.stability.initial.to_f, last_seen_at: nil,
                due_at: nil, recent: "", tier: 1, consecutive_correct: 0)
    end

    # One attempt on one rule-context. `weight` is 1.0, or 0.5 for errors that cannot be attributed to one slot.
    def update(state, correct:, at:, params: Params.default, weight: 1.0)
      state ||= initial(params)
      w = weight.to_f
      return state if w.zero? # a mistake that belongs to another rule (Learning::CauseAttribution): no evidence either way
      warm = correct && warm_retest?(state, at, params)
      w *= params.cold.weight if warm
      succ = (params.gamma * state.succ) + (correct ? w : 0.0)
      fail = (params.gamma * state.fail) + (correct ? 0.0 : w)
      stability = warm ? state.stability : next_stability(state.stability, correct, params, streak: correct ? state.consecutive_correct + 1 : 0)
      recent = (state.recent + (correct ? "1" : "0")).last(params.tier.window)

      new_state = State.new(succ: succ, fail: fail, n: state.n + 1, n_correct: state.n_correct + (correct ? 1 : 0),
                            stability: stability, last_seen_at: at, due_at: due_at_for(at, stability, params),
                            recent: recent, tier: state.tier, consecutive_correct: correct ? state.consecutive_correct + 1 : 0)
      new_tier, recent_after = ladder(new_state, recent, params)
      new_state.with(tier: new_tier, recent: recent_after)
    end

    # The previous attempt on this rule-context was a miss and is still fresh: a right answer now is weak evidence of knowing the rule.
    def warm_retest?(state, at, params)
      return false unless state.n.positive? && state.consecutive_correct.zero? && state.last_seen_at

      (at - state.last_seen_at) < params.cold.minutes * 60
    end

    # Pure fold over events [{correct:, weight:, at:}] (chronological). Used by the rebuilder and by property tests.
    def fold(events, params: Params.default, state: nil)
      events.reduce(state) do |acc, e|
        update(acc, correct: e.fetch(:correct), weight: e.fetch(:weight, 1.0), at: e.fetch(:at), params: params)
      end
    end

    def next_stability(stability, correct, params, streak: 0)
      s = params.stability
      factor = streak >= s.streak_after ? s.streak_x : s.correct_x
      correct ? [ stability * factor, s.max ].min : [ stability * s.wrong_x, s.min ].max
    end

    def due_at_for(at, stability, params)
      at + (stability * Math.log2(1.0 / params.theta) * SECONDS_PER_DAY)
    end

    # Tier ladder (A-19, AC-18): +1 when the recent window is accurate enough and long enough, -1 after repeated misses.
    # Changing the tier clears the window, so "attempts since the last change" is simply the window length. The decision
    # only looks at this RC's own evidence (fixed prior), which keeps the fold independent of other rule-contexts.
    def ladder(state, recent, params)
      t = params.tier
      own = own_p_hat(state, params)
      accuracy = recent.empty? ? 0.0 : recent.count("1").fdiv(recent.size)
      if recent.size >= t.min_since_change && accuracy >= t.up_accuracy && own > params.thresholds.weak && state.tier < t.max
        [ state.tier + 1, "" ]
      elsif recent.count("0") >= t.down_misses && state.tier > 1
        [ state.tier - 1, "" ]
      else
        [ state.tier, recent ]
      end
    end

    def own_p_hat(state, params)
      p_hat(state, prior: params.prior.tier_prior, params: params)
    end

    # Posterior mean of P(correct) given the prior p0 (back-off value, see Learning::Estimator).
    def p_hat(state, prior:, params: Params.default)
      return prior.to_f if state.nil?

      (state.succ + (params.k_prior * prior)) / (state.succ + state.fail + params.k_prior)
    end

    # Retrievability R in (0, 1]: 1 when just seen, halves every `stability` days.
    def retention(state, at)
      return 1.0 if state.nil? || state.last_seen_at.nil?

      days = [ (at - state.last_seen_at) / SECONDS_PER_DAY, 0.0 ].max
      2.0**(-days / state.stability)
    end

    # Mastery used for decisions: p_hat shrunk by the forgetting curve. A never-seen RC is just its prior.
    def effective(state, prior:, at:, params: Params.default)
      return prior.to_f if state.nil?

      p_hat(state, prior: prior, params: params) * (params[:lambda] + ((1.0 - params[:lambda]) * retention(state, at)))
    end

    # :weak / :mid / :good / :secure for a number; callers map "no row" to :new themselves.
    def classify(value, params = Params.default)
      th = params.thresholds
      if value <= th.weak then :weak
      elsif value >= th.mastered then :secure
      elsif value < th.mid then :mid
      else :good
      end
    end

    LEVEL = { new: 0, weak: 1, mid: 2, good: 3, secure: 4 }.freeze
  end
end
