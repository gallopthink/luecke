module Groups
  # Join by invite code (AC-53). Invalid, unknown, archived or expired codes all answer invalid_invite_code and change
  # nothing. Joining a group you are already in is a no-op that returns the group. Needs a display name.
  class Join
    def self.call(...) = new.call(...)

    def call(user:, code:, at: Time.current)
      raise AppError.new("display_name_required") if user.display_name.blank?

      group = Invite.lookup!(code, at: at)
      return group if GroupMembership.exists?(friend_group_id: group.id, user_id: user.id)

      GroupMembership.create!(friend_group: group, user: user, role: "member", joined_at: at)
      group
    rescue ActiveRecord::RecordInvalid => e
      raise AppError.from_record(e.record)
    rescue ActiveRecord::RecordNotUnique
      group # lost a double-click race: the first request already joined
    end
  end
end
