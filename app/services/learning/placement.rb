module Learning
  # Cold start and the running level estimate (docs/02-architecture.md 6.2/6.3, AC-11/12). The maths is
  # Learning::PlacementMath; this module reads/writes the user row.
  #
  #   target_for(user, history)  CEFR level the next placement item should come from (A1 for a new learner)
  #   estimate(user)             PlacementMath::Estimate from the user's masteries
  #   done?(user)                true from the 20th attempt on (the estimate is then exposed; it keeps updating)
  #   refresh!(user)             stores level_estimate / level_score / placement_completed_at
  module Placement
    module_function

    def target_for(_user = nil, history = [], params: Config.params)
      PlacementMath.target_level(history, params: params)
    end

    def done?(user, params: Config.params) = user.attempts_count >= params.placement_target

    # The level shown to the learner: needs a share of the level's rules started (cover_min), but a level already reached is held.
    def estimate(user, states: nil, at: Time.current, params: Config.params, catalog: CatalogCache.fetch)
      states ||= MasteryStore.load(user)
      Estimator.new(catalog: catalog, states: states, level: user.level_estimate, params: params)
               .level_estimate(at, attempts: user.attempts_count, coverage: true, hold: user.level_estimate)
    end

    # A level that was reached is kept through ordinary dips: the estimate must fall `hold_margin` below the entry score of the current
    # level (score = level index + 1 + progress) before the level goes down. Going up is immediate.
    def hold_level(current, est, params)
      return est unless current && est.reliable

      cur = Catalog.level_index(current)
      return est if cur.nil? || cur.zero? || Catalog.level_index(est.level) >= cur
      return est if est.score < (cur + 1) - params.placement.hold_margin

      est.with(level: current)
    end

    # Persists the estimate. Safe to call repeatedly (idempotent for unchanged inputs).
    def refresh!(user, states: nil, at: Time.current, params: Config.params)
      user.reload
      est = estimate(user, states: states, at: at, params: params)
      est = hold_level(user.level_estimate, est, params)
      attrs = { level_estimate: est.level, level_score: est.score }
      attrs[:placement_completed_at] = at if done?(user, params: params) && user.placement_completed_at.nil?
      user.update_columns(attrs.merge(updated_at: Time.current))
      est
    end
  end
end
