# JSON shape of components/schemas/User in docs/openapi.yaml.
class UserPresenter
  def self.call(user)
    {
      id: user.public_id,
      kind: user.kind,
      role: user.role,
      email: user.registered? ? user.email : nil,
      display_name: user.display_name,
      level_estimate: user.public_level_estimate,
      placement_done: user.placement_done?,
      points_total: user.points_total,
      leaderboard_eligible: user.leaderboard_eligible?,
      created_at: user.created_at.utc.iso8601,
      name_locked: user.name_locked?
    }
  end
end
