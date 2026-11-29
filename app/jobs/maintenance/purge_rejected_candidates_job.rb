module Maintenance
  # Rejected candidates are kept 30 days so the reasons stay inspectable (AC-25), then deleted.
  class PurgeRejectedCandidatesJob < ApplicationJob
    queue_as :default
    RETENTION = 30.days

    def perform(now: Time.current)
      ids = ::Exercise.where(status: "rejected").where(created_at: ...(now - RETENTION)).where.not(id: ::SessionItem.select(:exercise_id)).pluck(:id)
      ::ExerciseRuleContext.where(exercise_id: ids).delete_all
      ::Exercise.where(id: ids).delete_all
    end
  end
end
