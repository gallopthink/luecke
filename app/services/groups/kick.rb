module Groups
  # Owner removes a member (AC-72). The owner cannot kick themselves (they leave instead). Non-owners get 403,
  # non-members 404.
  module Kick
    module_function

    def call(owner:, group:, member_public_id:)
      group = Access.find_for_owner!(owner, group)
      target = User.find_by(public_id: member_public_id.to_s)
      membership = target && GroupMembership.find_by(friend_group_id: group.id, user_id: target.id)
      raise AppError.new("not_found") unless membership
      raise AppError.new("forbidden") if target.id == owner.id

      membership.destroy!
      true
    end
  end
end
