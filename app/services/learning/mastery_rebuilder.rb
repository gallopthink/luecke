module Learning
  # Replays a user's attempts (ordered by answered_at, ties by attempt id, `counts_for_mastery` only) through the pure
  # Learning::Mastery fold and rewrites the `masteries` cache rows (docs/02-architecture.md 6.2). `masteries` is a cache of
  # exactly this fold, so any bug in the incremental path is repairable by calling it. Used by the guest merge (6.5) and
  # by the admin rejection of a sentence (attempts excluded). Idempotent.
  class MasteryRebuilder
    # rc_ids: ids of the rule-contexts to rebuild; nil rebuilds every RC the user has attempts or rows for.
    # Returns the number of rule-contexts processed.
    def self.call(user, rc_ids: nil, params: Config.params, refresh_level: true)
      new(params).call(user, rc_ids, refresh_level)
    end

    def initialize(params)
      @params = params
    end

    def call(user, rc_ids, refresh_level)
      ids = (rc_ids.nil? ? all_rc_ids(user) : Array(rc_ids)).uniq
      events = events_by_rc(user, ids)
      ActiveRecord::Base.transaction do
        ids.each { |rc_id| rebuild_one(user, rc_id, events[rc_id] || []) }
      end
      Placement.refresh!(user, params: @params) if refresh_level
      ids.size
    end

    private

    def all_rc_ids(user)
      from_attempts = AttemptRuleContext.joins(:attempt).where(attempts: { user_id: user.id }).distinct.pluck(:rule_context_id)
      from_rows = UserMastery.where(user_id: user.id).pluck(:rule_context_id)
      from_attempts | from_rows
    end

    def events_by_rc(user, ids)
      AttemptRuleContext.joins(:attempt)
                        .where(attempts: { user_id: user.id, counts_for_mastery: true }, rule_context_id: ids)
                        .order("attempts.answered_at", "attempts.id", "attempt_rule_contexts.id")
                        .pluck(:rule_context_id, :correct, :weight, "attempts.answered_at")
                        .group_by(&:first)
    end

    def rebuild_one(user, rc_id, rows)
      if rows.empty?
        UserMastery.where(user_id: user.id, rule_context_id: rc_id).delete_all
        return
      end

      state = Mastery.fold(rows.map { |(_, ok, weight, at)| { correct: ok, weight: weight, at: at } }, params: @params)
      MasteryStore.write(user, rc_id, state)
    end
  end
end
