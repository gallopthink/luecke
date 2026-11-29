# JSON shape of components/schemas/Group for a member (the invite code is members-only).
class GroupPresenter
  def self.call(group, user, base_url: nil)
    Groups::Info.for(group, user, base_url: base_url).except(:invite_expired)
  end

  def self.list(user, base_url: nil)
    Groups::Access.list(user).map { |group| call(group, user, base_url: base_url) }
  end
end
