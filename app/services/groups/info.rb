module Groups
  # Group as the API/HTML shows it to a member (docs/api-contract.md 2.9). The invite code is members-only.
  module Info
    module_function

    def for(group, user, base_url: nil, at: Time.current)
      membership = GroupMembership.find_by(friend_group_id: group.id, user_id: user.id)
      raise AppError.new("not_found") unless membership

      code = group.invite_code
      { id: group.public_id, name: group.name, member_count: GroupMembership.where(friend_group_id: group.id).count, role: membership.role,
        invite_code: Invite.display(code), invite_url: base_url ? "#{base_url.to_s.chomp('/')}/g/#{code}" : "/g/#{code}",
        invite_expires_at: group.invite_expires_at&.utc&.iso8601, invite_expired: group.invite_expired?(at), created_at: group.created_at.utc.iso8601 }
    end
  end
end
