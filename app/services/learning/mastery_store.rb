module Learning
  # Persistence of the mastery fold: `masteries` rows <-> Learning::Mastery::State. The rows are a cache of the fold over
  # attempts (MasteryRebuilder can recompute them), never an independent source of truth.
  module MasteryStore
    Delta = Data.define(:rc_code, :before, :after, :correct, :state)

    module_function

    # {rc_code => State} for every rule-context the user has practised.
    def load(user)
      UserMastery.where(user_id: user.id).joins(:rule_context).pluck("rule_contexts.code", *COLUMNS).to_h do |code, *values|
        [ code, state_from(values) ]
      end
    end

    # Applies outcomes (Attribution::Outcome list) at `at`, persists the touched rows and returns one Delta per RC with
    # effective mastery before/after (back-off priors included). `states` may be passed to save the load.
    def apply!(user, outcomes, at:, params: Config.params, states: nil, catalog: CatalogCache.fetch)
      states ||= load(user)
      before = Estimator.new(catalog: catalog, states: states, level: user.level_estimate, params: params)
      updated = states.dup
      ordered = outcomes.sort_by(&:rc_code)
      ordered.each { |o| updated[o.rc_code] = Mastery.update(states[o.rc_code], correct: o.correct, weight: o.weight, at: at, params: params) }
      after = Estimator.new(catalog: catalog, states: updated, level: user.level_estimate, params: params)
      ids = RuleContext.where(code: ordered.map(&:rc_code)).pluck(:code, :id).to_h
      ordered.each { |o| write(user, ids.fetch(o.rc_code), updated.fetch(o.rc_code)) }
      ordered.map do |o|
        Delta.new(rc_code: o.rc_code, before: before.effective(o.rc_code, at), after: after.effective(o.rc_code, at), correct: o.correct,
                  state: updated[o.rc_code])
      end
    end

    COLUMNS = %i[evidence_succ evidence_fail n_attempts n_correct stability_days last_seen_at due_at current_tier recent_results consecutive_correct].freeze

    def state_from(values)
      succ, fail, n, n_correct, stability, last_seen, due, tier, recent, consecutive = values
      Mastery::State.new(succ: succ, fail: fail, n: n, n_correct: n_correct, stability: stability, last_seen_at: last_seen,
                         due_at: due, recent: recent.to_s, tier: tier, consecutive_correct: consecutive)
    end

    def write(user, rc_id, state)
      row = UserMastery.find_or_initialize_by(user_id: user.id, rule_context_id: rc_id)
      row.assign_attributes(evidence_succ: state.succ, evidence_fail: state.fail, n_attempts: state.n, n_correct: state.n_correct,
                            stability_days: state.stability, last_seen_at: state.last_seen_at, due_at: state.due_at,
                            current_tier: state.tier, recent_results: state.recent, consecutive_correct: state.consecutive_correct)
      row.save!
      row
    end
  end
end
