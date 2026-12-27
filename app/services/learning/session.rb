module Learning
  # The server-side session ("Runde"): 10 slots bound lazily to exercises, resumable for 7 days, unlimited "continue"
  # (docs/02-architecture.md 6.3, AC-34..38). Entry points for the HTML and API controllers:
  #
  #   Session.start(user, abandon_current: false)  -> Started{session, item}      409 session_in_progress otherwise
  #   Session.current(user)                         -> LearningSession | nil       (expires sessions idle > 7 days)
  #   Session.next_item(session)                    -> SessionItem                 idempotent while unanswered
  #   Session.submit(item:, answer:, client_attempt_id:, time_ms:) -> RecordAttempt::Result
  #   Session.recap(session)                        -> Hash (frozen at completion)
  #   Session.abandon(session)
  #   Session.replace_item!(item, reason:)          report hook: swap an unanswered item for the same RC
  module Session
    Started = Data.define(:session, :item)

    module_function

    def start(user, abandon_current: false, now: Time.current, params: Config.params, pool: ActiveRecordPool.new)
      ActiveRecord::Base.transaction do
        open = current(user, now: now, params: params)
        if open
          raise AppError.new("session_in_progress", details: { session_id: open.public_id }) unless abandon_current

          abandon(open, now: now)
        end

        state = StateLoader.call(user, now: now, params: params)
        rng = Random.new(Zlib.crc32("#{user.public_id}:#{user.attempts_count}:#{now.to_i}"))
        plan = Selection.plan_session(state: state, rng: rng, params: params)
        # a rule that does not get in is repaired inside the round, spaced over days (Learning::Repair; the whole Turbo round is retired)
        if (repair = Repair.pick(user, state, params, now: now))
          contrast = Repair.contrast(user, repair)
          contrast = Turbo.contrast(repair) if contrast.nil? # false: the misses were in the noun or adjective, no case look-alike
          plan = plan.merge(repair: repair, repair_contrast: contrast.presence)
        end
        session = LearningSession.create!(user: user, status: "in_progress", size: plan[:slots].size, placement: state.placement?(params),
                                          plan: stored_plan(plan, state, params, user), started_at: now, last_activity_at: now)
        Started.new(session: session, item: bind_next(session, now: now, params: params, pool: pool, state: state))
      end
    rescue ActiveRecord::RecordNotUnique
      open = current(user, now: now, params: params)
      raise unless open

      raise AppError.new("session_in_progress", details: { session_id: open.public_id })
    end

    # The open session, or nil. A session idle for more than `resume_days` is abandoned here (its attempts stay counted).
    def current(user, now: Time.current, params: Config.params)
      session = LearningSession.in_progress.find_by(user_id: user.id) or return nil
      return session unless expired?(session, now, params)

      abandon(session, now: now)
      nil
    end

    def expired?(session, now, params)
      last = session.last_activity_at || session.started_at || session.created_at
      now - last > params.session.resume_days.days
    end

    def next_item(session, now: Time.current, params: Config.params, pool: ActiveRecordPool.new)
      assert_open!(session, now, params)
      session.with_lock do
        unanswered = session.session_items.status_served.order(:position).last
        raise AppError.new("session_completed") if unanswered.nil? && session.answered_count >= session.size

        unanswered || bind_next(session, now: now, params: params, pool: pool)
      end
    end

    def submit(item:, answer:, client_attempt_id:, time_ms: nil, grader: ContentGrader.new, feedback_builder: DefaultFeedback,
               now: Time.current, params: Config.params)
      raise AppError.new("empty_answer") if answer.to_s.strip.empty?

      answer = Content::Exercises.full_answer(item.exercise, answer) # "___ Sätze": the given noun completes the answer

      replay = Attempt.exists?(user_id: item.user_id, client_attempt_id: client_attempt_id)
      unless replay
        guard_item!(item)
        assert_open!(item.learning_session, now, params)
      end
      ActiveRecord::Base.transaction do
        item.lock!
        # A concurrent request may have answered the item between the first guard and the lock (different idempotency key):
        # decide again on the locked, fresh row.
        guard_item!(item) unless replay
        grading = replay ? nil : grader.grade(exercise: item.exercise, typed: answer)
        if grading && !grading.record
          unrecorded(item, grading)
        else
          RecordAttempt.call(item: item, grading: grading, raw_answer: answer, client_attempt_id: client_attempt_id, time_ms: time_ms, at: now,
                             feedback_builder: feedback_builder, params: params)
        end
      end
    end

    def recap(session, params: Config.params)
      return session.recap.deep_symbolize_keys if session.completed? && session.recap.present?

      raise AppError.new("session_not_completed") if session.in_progress?

      RecapBuilder.build(session, params: params)
    end

    def abandon(session, now: Time.current)
      return session unless session.in_progress?

      session.update!(status: "abandoned", abandoned_at: now)
      session
    end

    # Report hook (docs/02-architecture.md 13.3): the reported unanswered item is swapped for another exercise of the same
    # rule-context; the old row stays as `replaced` (the reporter never sees that exercise again, see Exclusions).
    def replace_item!(item, reason:, at: Time.current, params: Config.params, pool: ActiveRecordPool.new)
      session = item.learning_session
      item.with_lock do
        if item.status_served? && session.in_progress?
          item.update!(status: "replaced", replaced_reason: reason)
          state = StateLoader.call(item.user, now: at, params: params)
          bind(session, item.position, item.slot_kind, item.rule_context.code, at: at, params: params, pool: pool, state: state)
        end
      end
    end

    def plan_of(session)
      raw = session.plan
      if raw.is_a?(Array)
        { slots: raw, focus: [], eff0: {}, path0: nil }
      else
        raw ||= {}
        { slots: Array(raw["slots"]), focus: Array(raw["focus"]), eff0: raw["eff0"] || {}, path0: raw["path0"], turbo: raw["turbo"],
          turbo_contrast: raw["turbo_contrast"], repair: raw["repair"], repair_contrast: raw["repair_contrast"] }
      end
    end

    # --- internals -----------------------------------------------------------------------------------------------

    def stored_plan(plan, state, params, user)
      est = state.estimator(params)
      eff0 = state.states.keys.to_h { |code| [ code, est.effective(code, state.now).round(4) ] }
      # path0: where the learner stood on the way to the next level, replayed on the recap screen (RecapProgress)
      path0 = RecapProgress.snapshot(user, states: state.states, at: state.now, params: params, catalog: state.catalog)
      { "slots" => plan[:slots], "focus" => plan[:focus], "eff0" => eff0, "path0" => path0, "turbo" => plan[:turbo], "turbo_contrast" => plan[:turbo_contrast],
        "repair" => plan[:repair], "repair_contrast" => plan[:repair_contrast] }.compact
    end

    def bind_next(session, now:, params:, pool:, state: nil)
      position = session.session_items.where.not(status: "replaced").count + 1
      plan = plan_of(session)
      kind = plan[:slots][position - 1] or raise AppError.new("session_completed")
      target = Turbo.target_for(plan[:turbo], plan[:turbo_contrast], position) || Repair.target_for(plan, position)
      # turbo (old rounds still open) and repair work on the very words the learner misses in that rule (Turbo.missed_word_exercise)
      if plan[:turbo] || Repair.target_for(plan, position)
        ex = Turbo.missed_word_exercise(session.user, session, target) || (Repair.target_for(plan, position) && Repair.any_exercise(session, target))
        return bind_exercise(session, position, ex, ex.primary_rule_context, "drill", at: now) if ex
      end

      bind(session, position, kind, target, at: now, params: params, pool: pool, state: state)
    end

    # Selects and inserts the session item for `position`. `target_rc` pins the rule-context (replacement of a reported item).
    def bind(session, position, kind, target_rc, at:, params:, pool:, state: nil)
      user = session.user
      state ||= StateLoader.call(user, now: at, params: params)
      # a sentence answered wrong earlier comes back as it is (RetryQueue); not for the replacement of a reported item
      if target_rc.nil? && (again = RetryQueue.due_exercise(user, session, position: position, now: at, excluded_ids: state.excluded_ids))
        return bind_exercise(session, position, again, again.primary_rule_context, "review", at: at)
      end
      res = Selector.pick(user: user, session: session, slot_kind: kind, position: position, pool: pool, params: params, now: at, state: state,
                          target_rc: target_rc)
      exercise = Exercise.find(res.exercise_id)
      # A neighbour fallback tests the neighbour's rule-context: the item (and so the recap and the variety history) names the
      # RC the sentence really belongs to, never the slot's target (D-6). Mastery is credited from the exercise's own tags.
      owner_code = res.fallback == :neighbour ? (res.pick.candidate.primary_rc || res.rc_code) : res.rc_code
      rc = RuleContext.find_by!(code: owner_code)
      item = SessionItem.create!(learning_session: session, user: user, exercise: exercise, rule_context: rc, position: position,
                                 slot_kind: res.slot_kind, target_tier: res.tier, status: "served", served_at: at,
                                 chip_order: ChipOrder.call(exercise.chips, seed: Zlib.crc32("#{session.public_id}:#{position}:#{exercise.id}")))
      Exercise.update_counters(exercise.id, served_count: 1)
      session.update_columns(last_activity_at: at)
      request_top_up(res, state, pool, params)
      item
    end

    def bind_exercise(session, position, exercise, rc, kind, at:)
      item = SessionItem.create!(learning_session: session, user: session.user, exercise: exercise, rule_context: rc, position: position,
                                 slot_kind: kind, target_tier: exercise.tier, status: "served", served_at: at,
                                 chip_order: ChipOrder.call(exercise.chips, seed: Zlib.crc32("#{session.public_id}:#{position}:#{exercise.id}")))
      Exercise.update_counters(exercise.id, served_count: 1)
      session.update_columns(last_activity_at: at)
      item
    end

    def request_top_up(res, state, pool, params)
      if res.cause == :supply
        TopUp.request(rc_code: res.rc_code, reason: "variety_relaxed")
      elsif res.fallback
        TopUp.request(rc_code: res.rc_code, reason: "low_supply")
      elsif pool.respond_to?(:unseen_supply) &&
            pool.unseen_supply(res.rc_code, state.served_ids | [ res.exercise_id ]) < params.low_water
        TopUp.request(rc_code: res.rc_code, reason: "low_supply")
      end
    end

    # Completed -> session_completed; abandoned or idle past the resume window -> not_found (the round is gone).
    def assert_open!(session, now, params)
      raise AppError.new("session_completed") if session.completed?
      abandon(session, now: now) if session.in_progress? && expired?(session, now, params)
      raise AppError.new("not_found") if session.abandoned?
    end

    def guard_item!(item)
      raise AppError.new("not_found") if item.status_replaced?

      if item.status_answered?
        raise AppError.new("already_answered", details: { feedback: item.attempt&.feedback })
      end
    end

    # Input that must not count as an attempt (whole sentence typed): feedback with the hint only, nothing recorded.
    def unrecorded(item, grading)
      session = item.learning_session
      RecordAttempt::Result.new(attempt: nil, item: item, session: session, user: item.user, exercise: item.exercise, grading: grading, deltas: [],
                                points: {}, progress: { answered: session.answered_count, of: session.size, correct: session.correct_count },
                                session_complete: false, replayed: false, feedback: { "hint" => grading.hint, "verdict" => grading.verdict, "recorded" => false })
    end
  end
end
