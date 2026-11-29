# JSON shape of components/schemas/ReviewEntry: one queue entry per reported sentence or reported display name.
class ReviewEntryPresenter
  def self.sentence(entry)
    { kind: "sentence", exercise: AdminExercisePresenter.call(entry.exercise), quarantined: entry.exercise.status_flagged?,
      reports: entry.reports.map { |r| report(r) } }
  end

  def self.name(entry)
    { kind: "name", user: UserPresenter.call(entry.user), reports: entry.reports.map { |r| report(r) } }
  end

  def self.report(r)
    { id: r.public_id, category: r.category, note: r.note, reporter_id: r.user.public_id, reporter_kind: r.reporter_kind, counted: r.counted,
      times_reported: r.times_reported, created_at: r.created_at.utc.iso8601 }
  end
end
