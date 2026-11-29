module Groups
  # Owner replaces the invite code; the old code stops working and the 30-day expiry restarts (AC-72).
  module RotateInvite
    module_function

    def call(owner:, group:, at: Time.current, params: Learning::Config.params)
      group = Access.find_for_owner!(owner, group)
      group.update!(invite_code: Invite.fresh_code, invite_expires_at: at + Invite.ttl(params))
      group
    end
  end
end
