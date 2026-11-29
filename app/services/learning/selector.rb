module Learning
  # DB entry point of the selector (docs/02-architecture.md 4.1): loads the learner snapshot, runs the pure Selection and
  # returns what Session needs to bind an item. The seed is hash(session id, position), so a replayed session is reproducible.
  module Selector
    Result = Data.define(:pick, :rc_code, :exercise_id, :tier, :fallback, :relaxed, :cause, :slot_kind) do
      def supply_problem? = cause == :supply || %i[neighbour least_recent any].include?(fallback)
    end

    module_function

    # session: LearningSession, slot_kind: "drill" | "frontier" | "review" | "placement", position: 1-based.
    # Raises AppError pool_empty when no exercise can be served for any rule-context.
    def pick(user:, session:, slot_kind:, position:, pool: ActiveRecordPool.new, params: Config.params, now: Time.current, state: nil, target_rc: nil)
      state ||= StateLoader.call(user, now: now, params: params)
      ctx = session_context(session, params)
      rng = Random.new(Zlib.crc32("#{session.public_id}:#{position}"))
      pick = Selection.pick(state: state, kind: slot_kind, session: ctx, pool: pool, rng: rng, params: params, pinned: target_rc)
      raise AppError.new("pool_empty") unless pick

      Result.new(pick: pick, rc_code: pick.rc_code, exercise_id: pick.exercise_id, tier: pick.tier, fallback: pick.fallback,
                 relaxed: pick.relaxed, cause: pick.cause, slot_kind: pick.slot_kind)
    end

    def session_context(session, params)
      plan = Session.plan_of(session)
      slots = plan[:slots]
      items = session.session_items.where.not(status: "replaced").joins(:exercise, :rule_context).order(:position)
                     .pluck(:exercise_id, "rule_contexts.code", "exercises.frame_id", "exercises.head_lemma", "exercises.domain",
                            "exercises.register", "exercises.tier", :slot_kind, "exercises.sentence_before", "exercises.sentence_after", "exercises.sentence_key", "exercises.trigger_key")
                     .map { |id, code, frame, lemma, domain, register, tier, kind, before, after, key, trigger| Served.new(exercise_id: id, rc_code: code, frame_id: frame, head_lemma: lemma, domain: domain, register: register, tier: tier, slot_kind: kind, text_key: TextKey.call(before, after), sentence_key: key, trigger_key: trigger) }
      SessionContext.new(key: session.public_id, items: items, focus: plan[:focus], drill_total: slots.count("drill"))
    end
  end
end
