
module Learning
  # Spaced-repetition scheduling on top of Mastery (docs/02-architecture.md 6.2).
  module Scheduler
    module_function

    # Time at which retrievability falls to theta. nil for a state that has never been practised.
    def due_at(state, params = Params.default)
      return nil if state.nil? || state.last_seen_at.nil?

      Mastery.due_at_for(state.last_seen_at, state.stability, params)
    end

    def due?(state, at, params = Params.default)
      due = due_at(state, params)
      !due.nil? && at >= due
    end

    # How overdue, in units of the RC's own stability (0 when not due), capped so one very old RC cannot dominate.
    def overdue_factor(state, at, params = Params.default)
      due = due_at(state, params)
      return 0.0 if due.nil? || at < due

      [ ((at - due) / Mastery::SECONDS_PER_DAY) / state.stability, params.selector.overdue_cap ].min
    end

    # Drill priority: the weaker and the more overdue, the higher.
    def priority(state, mastery_value, at, params = Params.default)
      (1.0 - mastery_value) * (1.0 + overdue_factor(state, at, params))
    end
  end
end
