module Groups
  # A member leaves (AC-55): they vanish from that board, their points stay on every other board. When the owner leaves,
  # the longest-standing member inherits the group; the last member leaving archives it (its code stops working).
  module Leave
    module_function

    def call(user:, group:, at: Time.current)
      group = Access.find_for_member!(user, group)
      FriendGroup.transaction do
        membership = GroupMembership.find_by!(friend_group_id: group.id, user_id: user.id)
        membership.destroy!
        heir = GroupMembership.where(friend_group_id: group.id).order(:joined_at, :id).first
        if heir.nil?
          group.update!(archived_at: at)
        elsif group.owner_id == user.id
          group.update!(owner_id: heir.user_id)
          heir.update!(role: "owner")
        end
      end
      true
    end
  end
end
