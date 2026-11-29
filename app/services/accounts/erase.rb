module Accounts
  # Account deletion (GDPR erasure, docs/api-contract.md endpoint 12): everything the user owns goes, in FK order.
  # Re-authentication: registered users send their password, guests confirm explicitly.
  class Erase
    def self.call(...) = new.call(...)

    def self.purge!(user) = new.purge!(user)

    def call(user:, password: nil, confirmed: false)
      reauthenticate!(user, password, confirmed)
      purge!(user)
    end

    def purge!(user)
      User.transaction do
        user = User.lock.find(user.id)
        detach_groups(user)
        delete_learning_data(user)
        delete_reports(user)
        delete_merges_and_identity(user)
        user.destroy!
      end
      true
    end

    private

    def reauthenticate!(user, password, confirmed)
      if user.registered?
        identity = user.identity
        raise AppError.validation({ password: [ I18n.t("errors.password.required") ] }, codes: { password: [ "blank" ] }) if password.blank?
        unless identity && password.to_s.bytesize <= Identity::PASSWORD_MAX_BYTES && identity.authenticate(password.to_s)
          raise AppError.new("invalid_credentials")
        end
      else
        raise AppError.validation({ base: [ I18n.t("errors.delete.confirm_required") ] }, codes: { base: [ "confirm_required" ] }) unless confirmed
      end
    end

    # Groups the user owns pass to the longest-standing other member; without one they disappear.
    def detach_groups(user)
      FriendGroup.where(owner_id: user.id).find_each do |group|
        heir = group.group_memberships.where.not(user_id: user.id).order(:joined_at, :id).first
        if heir
          group.update!(owner_id: heir.user_id)
          heir.update!(role: "owner")
        else
          GroupMembership.where(friend_group_id: group.id).delete_all
          group.destroy!
        end
      end
      GroupMembership.where(user_id: user.id).delete_all
    end

    def delete_learning_data(user)
      attempt_ids = Attempt.where(user_id: user.id).select(:id)
      event_ids = PointsEvent.where(user_id: user.id).select(:id)
      PointsEventTopic.where(points_event_id: event_ids).delete_all
      PointsEventTopic.where(user_id: user.id).delete_all
      PointsEvent.where(user_id: user.id).delete_all
      AttemptRuleContext.where(attempt_id: attempt_ids).delete_all
      ErrorReport.where(session_item_id: SessionItem.where(user_id: user.id).select(:id)).update_all(session_item_id: nil)
      Attempt.where(user_id: user.id).delete_all
      SessionItem.where(user_id: user.id).delete_all
      LearningSession.where(user_id: user.id).delete_all
      UserMastery.where(user_id: user.id).delete_all
      ProgressSnapshot.where(user_id: user.id).delete_all
      WordStat.where(user_id: user.id).delete_all
      WordDrill.where(user_id: user.id).delete_all
    end

    def delete_reports(user)
      ErrorReport.where(user_id: user.id).or(ErrorReport.where(reported_user_id: user.id)).delete_all
      ErrorReport.where(reviewed_by_id: user.id).update_all(reviewed_by_id: nil)
    end

    def delete_merges_and_identity(user)
      UserMerge.where(source_user_id: user.id).or(UserMerge.where(target_user_id: user.id)).delete_all
      User.where(merged_into_id: user.id).update_all(merged_into_id: nil)
      AuthToken.where(user_id: user.id).delete_all
      Identity.where(user_id: user.id).delete_all
    end
  end
end
