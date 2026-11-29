module Maintenance
  # Reservations that stayed `running` past the reaper window become `failed` (their cost stays counted).
  class ReapGenerationRunsJob < ApplicationJob
    queue_as :default

    def perform = Content::Budget.reap!
  end
end
