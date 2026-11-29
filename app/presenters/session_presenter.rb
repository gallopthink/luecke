# JSON shape of components/schemas/Session in docs/openapi.yaml.
class SessionPresenter
  def self.call(session)
    {
      id: session.public_id, status: session.status, size: session.size, answered: session.answered_count, correct: session.correct_count,
      points_earned: session.points_earned, placement: session.placement ? true : false,
      started_at: session.started_at.utc.iso8601, completed_at: session.completed_at&.utc&.iso8601
    }
  end
end
