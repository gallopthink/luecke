module Learning
  # Report-driven exclusion hooks for the selector (docs/02-architecture.md 13.3):
  #  * a counted sentence report hides the exercise for its reporter immediately and forever
  #  * quarantined (`flagged`) and retired exercises are not servable, so the pool already drops them
  #  * reporting never erases misses; only an admin rejection excludes the attempts on a sentence (retire_attempts!)
  #  * at most `reports.daily_exclusion_cap` (config/content.yml, 20) report-based exclusions per user and Berlin day (further
  #    reports are stored with counted = false)
  #
  # The one implementation of the cap and of the admin-rejection exclusion: Reports::Create and Reports::Review call it.
  module Exclusions
    module_function

    def daily_cap(settings = Content::Settings.current) = settings.dig(:reports, :daily_exclusion_cap).to_i

    def exercise_ids_for(user)
      ErrorReport.where(user_id: user.id, kind: "sentence", counted: true).where.not(exercise_id: nil).pluck(:exercise_id)
    end

    def excluded?(user, exercise) = ErrorReport.exists?(user_id: user.id, kind: "sentence", counted: true, exercise_id: exercise.id)

    # How many report-based exclusions the user created today (Europe/Berlin).
    def used_today(user, at: Time.current)
      day = at.in_time_zone("Europe/Berlin")
      ErrorReport.where(user_id: user.id, kind: "sentence", counted: true, created_at: day.beginning_of_day..day.end_of_day).count
    end

    def cap_reached?(user, at: Time.current, cap: daily_cap) = used_today(user, at: at) >= cap

    # Admin rejected the sentence (answer-key bug): its attempts stop counting and the affected masteries are rebuilt
    # (rebuild: :later queues Content::RebuildMasteryJob for the admin request, :now does it inline, :none skips it).
    # Returns the number of attempts excluded. Points already awarded stay (the learner did nothing wrong).
    def retire_attempts!(exercise, rebuild: :now, params: Config.params, now: Time.current)
      scope = Attempt.where(exercise_id: exercise.id, counts_for_mastery: true)
      affected = scope.pluck(:user_id).uniq
      count = scope.update_all(counts_for_mastery: false, excluded_reason: "retired", updated_at: now)
      case rebuild
      when :later then Content::RebuildMasteryJob.perform_later(exercise.id)
      when :now
        rc_ids = ExerciseRuleContext.where(exercise_id: exercise.id).pluck(:rule_context_id)
        User.where(id: affected).find_each { |u| MasteryRebuilder.call(u, rc_ids: rc_ids, params: params) }
      end
      count
    end

    # A reported exercise that is the learner's current one gets a replacement of the same rule-context (AC-60):
    #  * unanswered: the item is swapped in place;
    #  * answered (feedback on screen, nothing newer served): the next slot of the round is bound to the same rule-context, so
    #    "Weiter" leads to the replacement. The attempt itself is untouched. A finished round has no next slot (nil).
    # Returns the replacement SessionItem or nil.
    def replace_unanswered!(user, exercise, at: Time.current)
      open = SessionItem.status_served.joins(:learning_session).where(user_id: user.id, exercise_id: exercise.id,
                                                                      learning_sessions: { status: "in_progress" }).order(:id).last
      return Session.replace_item!(open, reason: "reported", at: at) if open

      replace_after_answered!(user, exercise, at: at)
    end

    def replace_after_answered!(user, exercise, at:, params: Config.params, pool: ActiveRecordPool.new)
      item = SessionItem.status_answered.joins(:learning_session).where(user_id: user.id, exercise_id: exercise.id,
                                                                        learning_sessions: { status: "in_progress" }).order(:id).last
      return nil unless item

      session = item.learning_session
      position = item.position + 1
      kind = Session.plan_of(session)[:slots][position - 1]
      newer = session.session_items.where.not(status: "replaced").where("position >= ?", position).exists?
      return nil if kind.nil? || newer

      session.with_lock do
        return nil if session.session_items.where.not(status: "replaced").where("position >= ?", position).exists?

        Session.bind(session, position, kind, item.rule_context.code, at: at, params: params, pool: pool)
      end
    end
  end
end
