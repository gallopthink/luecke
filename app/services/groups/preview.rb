module Groups
  # What the invite landing page shows before joining: name and member count, nothing else (no member data).
  module Preview
    module_function

    def call(code:, at: Time.current)
      group = Invite.lookup!(code, at: at)
      { name: group.name, member_count: GroupMembership.where(friend_group_id: group.id).count }
    end
  end
end
