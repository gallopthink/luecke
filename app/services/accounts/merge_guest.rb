module Accounts
  # Merges a retired guest G into account A by REASSIGNING rows (never copying), docs/02-architecture.md 6.5.
  # One transaction, rows locked in ascending id order, idempotent through `user_merges`:
  # a second call returns the stored summary with `already: true` and changes nothing.
  class MergeGuest
    Summary = Data.define(:merged, :already, :attempts, :points, :sessions, :rule_contexts_rebuilt) do
      def to_h = { merged: merged, attempts: attempts, points: points, sessions: sessions, rule_contexts_rebuilt: rule_contexts_rebuilt }
      def self.nothing = new(merged: false, already: false, attempts: 0, points: 0, sessions: 0, rule_contexts_rebuilt: 0)
    end

    def self.call(...) = new.call(...)

    def call(guest:, account:, at: Time.current)
      stored = UserMerge.find_by(source_user_id: guest.id)
      return summary_from(stored) if stored

      validate!(guest, account)
      User.transaction do
        g, a = lock_in_order(guest, account)
        stats = move_everything(g, a, at)
        retire_guest(g, a, stats, at)
        Summary.new(merged: true, already: false, **stats.slice(*Summary.members - %i[merged already]))
      end
    rescue ActiveRecord::RecordNotUnique
      # A concurrent merge of the same guest won the race: report its stored result.
      stored = UserMerge.find_by(source_user_id: guest.id)
      raise unless stored

      summary_from(stored)
    end

    private

    def validate!(guest, account)
      invalid = !guest.guest? || guest.id == account.id || guest.merged_into_id.present? || !account.registered?
      raise AppError.validation({ guest_token: [ I18n.t("errors.merge.not_mergeable") ] }) if invalid
    end

    def summary_from(stored)
      s = (stored.stats || {}).symbolize_keys
      Summary.new(merged: false, already: true, attempts: s[:attempts].to_i, points: s[:points].to_i,
                  sessions: s[:sessions].to_i, rule_contexts_rebuilt: s[:rule_contexts_rebuilt].to_i)
    end

    def lock_in_order(guest, account)
      locked = User.where(id: [ guest.id, account.id ]).order(:id).lock.index_by(&:id)
      [ locked.fetch(guest.id), locked.fetch(account.id) ]
    end

    def move_everything(g, a, at)
      dropped = drop_duplicate_attempts(g, a)
      stats = {
        attempts: Attempt.where(user_id: g.id).count,
        points: PointsEvent.where(user_id: g.id).sum(:points),
        sessions: LearningSession.where(user_id: g.id).count,
        rule_contexts_rebuilt: 0
      }
      resolve_open_session_conflict(g, a, at)
      reassign(g, a)
      stats[:dropped_duplicates] = dropped
      stats[:rule_contexts_rebuilt] = merge_masteries(g, a)
      merge_groups(g, a)
      merge_reports(g, a)
      merge_profile(g, a)
      recompute_counters(a)
      stats
    end

    # (user_id, client_attempt_id) collisions: keep the account's, delete the guest's incl. points rows.
    def drop_duplicate_attempts(g, a)
      clashing = Attempt.where(user_id: g.id, client_attempt_id: Attempt.where(user_id: a.id).select(:client_attempt_id)).pluck(:id, :session_item_id)
      return 0 if clashing.empty?

      attempt_ids = clashing.map(&:first)
      event_ids = PointsEvent.where(attempt_id: attempt_ids).pluck(:id)
      PointsEventTopic.where(points_event_id: event_ids).delete_all
      PointsEvent.where(id: event_ids).delete_all
      AttemptRuleContext.where(attempt_id: attempt_ids).delete_all
      Attempt.where(id: attempt_ids).delete_all
      SessionItem.where(id: clashing.map(&:last)).update_all(status: "replaced", replaced_reason: "duplicate_attempt")
      attempt_ids.size
    end

    # Both sides have an open round: the account's wins, the guest's is abandoned (its attempts stay counted).
    def resolve_open_session_conflict(g, a, at)
      return unless LearningSession.in_progress.exists?(user_id: a.id)

      LearningSession.in_progress.where(user_id: g.id).update_all(status: "abandoned", abandoned_at: at)
    end

    def reassign(g, a)
      [ Attempt, LearningSession, SessionItem, PointsEvent, PointsEventTopic ].each do |model|
        model.where(user_id: g.id).update_all(user_id: a.id)
      end
    end

    # Union of attempts, not min/max: drop the guest's rows and replay everything for the touched rule-contexts.
    def merge_masteries(g, a)
      rc_ids = UserMastery.where(user_id: [ g.id, a.id ]).distinct.pluck(:rule_context_id)
      UserMastery.where(user_id: g.id).delete_all
      ProgressSnapshot.where(user_id: g.id).delete_all # the account keeps its own history; the replayed mastery is snapshotted again
      Learning::MasteryRebuilder.call(a, rc_ids: rc_ids)
      merge_word_memory(g, a)
      rc_ids.size
    end

    # Word memory: the account keeps its own row for a word it already has; the guest's other words move over.
    def merge_word_memory(g, a)
      WordStat.where(user_id: g.id)
              .where("NOT EXISTS (SELECT 1 FROM word_stats w2 WHERE w2.user_id = ? AND w2.lemma = word_stats.lemma AND w2.kind = word_stats.kind)", a.id)
              .update_all(user_id: a.id)
      WordStat.where(user_id: g.id).delete_all
      WordDrill.where(user_id: g.id).update_all(user_id: a.id)
    end

    def merge_groups(g, a)
      member_of = GroupMembership.where(user_id: a.id).pluck(:friend_group_id)
      GroupMembership.where(user_id: g.id, friend_group_id: member_of).delete_all
      GroupMembership.where(user_id: g.id).update_all(user_id: a.id)
      FriendGroup.where(owner_id: g.id).find_each do |group|
        group.update!(owner_id: a.id)
        GroupMembership.where(friend_group_id: group.id, user_id: a.id).update_all(role: "owner")
      end
    end

    def merge_reports(g, a)
      ErrorReport.where(user_id: g.id).find_each do |report|
        twin = ErrorReport.where.not(id: report.id).find_by(kind: report.kind, user_id: a.id,
                                                             exercise_id: report.exercise_id, reported_user_id: report.reported_user_id)
        if twin
          twin.update!(times_reported: twin.times_reported + report.times_reported)
          report.destroy!
        else
          report.update!(user_id: a.id)
        end
      end
      # Reports ABOUT the retired guest's name now concern the account (unless the account already has one).
      ErrorReport.where(reported_user_id: g.id).find_each do |report|
        dup = ErrorReport.exists?(kind: "name", reported_user_id: a.id, user_id: report.user_id)
        dup ? report.destroy! : report.update!(reported_user_id: a.id)
      end
    end

    def merge_profile(g, a)
      if a.display_name.blank? && g.display_name.present?
        name, key = g.display_name, g.display_name_key
        g.update!(display_name: nil, display_name_key: nil) # release the unique key first
        a.update!(display_name: name, display_name_key: key)
      end
      a.update!(level_estimate: higher_level(a.level_estimate, g.level_estimate),
                level_score: [ a.level_score, g.level_score ].max,
                placement_completed_at: [ a.placement_completed_at, g.placement_completed_at ].compact.min)
    end

    def higher_level(x, y)
      [ x, y ].compact.max_by { |l| User::LEVELS.index(l) }
    end

    # Counters are recomputed from the tables, not added, so a repeated run cannot double count (AC-42).
    def recompute_counters(a)
      a.update!(
        attempts_count: Attempt.where(user_id: a.id).count,
        correct_count: Attempt.where(user_id: a.id, correct: true).count,
        points_total: PointsEvent.where(user_id: a.id).sum(:points)
      )
    end

    def retire_guest(g, a, stats, at)
      g.auth_tokens.where(revoked_at: nil).update_all(revoked_at: at)
      g.update!(merged_into_id: a.id, attempts_count: 0, correct_count: 0, points_total: 0, display_name: nil, display_name_key: nil)
      UserMerge.create!(source_user: g, target_user: a, stats: stats, merged_at: at)
    end
  end
end
