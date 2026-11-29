module Reports
  # Admin decision on a quarantined sentence (AC-62).
  module Review
    module_function

    # flagged -> active; open reports resolved as sentence_approved. The reporters stay hidden from it (their report row remains).
    def approve!(exercise, admin:, note: nil, now: Time.current)
      ::ErrorReport.transaction do
        Content::Pool.reactivate!(exercise, now: now)
        resolve(exercise, "sentence_approved", admin, note, now)
      end
      exercise
    end

    # -> retired for good; open reports resolved as sentence_rejected; attempts on it leave mastery (excluded_reason retired); rebuild queued.
    def reject!(exercise, admin:, note: nil, now: Time.current)
      ::ErrorReport.transaction do
        Content::Pool.retire!(exercise, now: now)
        resolve(exercise, "sentence_rejected", admin, note, now)
      end
      Learning::Exclusions.retire_attempts!(exercise, rebuild: :later, now: now)
      exercise
    end

    def resolve(exercise, resolution, admin, note, now)
      ::ErrorReport.where(exercise_id: exercise.id, kind: "sentence", status: "open")
                   .update_all(status: "resolved", resolution: resolution, reviewed_by_id: admin&.id, reviewed_at: now, review_note: note, updated_at: now)
    end
  end
end
