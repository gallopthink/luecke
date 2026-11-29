module Learning
  # What the engine needs from the exercise pool (docs/02-architecture.md 4.1 `Content::Pool`). Implementations:
  # Learning::ActiveRecordPool (production, reads `exercises`), Learning::MemoryPool (tests and simulation).
  module PoolPort
    # Servable exercises tagged with the rule-context (primary or secondary), as Array<Learning::Candidate>.
    # Hidden-for-this-learner filtering is done by the selector (LearnerState#excluded_ids), not by the pool.
    def candidates(_rc_code) = raise(NotImplementedError, "#{self.class}#candidates")

    # Servable exercises whose trigger (the verb or preposition that decides the form) is `trigger_key`, any rule-context.
    # Pools without trigger data answer [] and the selector falls back to the normal slot kinds.
    def trigger_candidates(_trigger_key) = []
  end
end
