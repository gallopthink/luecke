module Groups
  # Scoped lookups: a group exists for you only if you are a member (no existence leak, AC-54).
  module Access
    module_function

    def find_for_member!(user, group)
      record = group.is_a?(FriendGroup) ? group : FriendGroup.find_by(public_id: group.to_s)
      ok = record && record.archived_at.nil? && GroupMembership.exists?(friend_group_id: record.id, user_id: user.id)
      raise AppError.new("not_found") unless ok

      record
    end

    def find_for_owner!(user, group)
      record = find_for_member!(user, group)
      raise AppError.new("forbidden") unless record.owner_id == user.id

      record
    end

    def list(user)
      FriendGroup.joins(:group_memberships).where(group_memberships: { user_id: user.id }, archived_at: nil).order("group_memberships.joined_at", :id)
    end
  end
end
