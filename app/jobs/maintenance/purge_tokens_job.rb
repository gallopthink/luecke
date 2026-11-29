module Maintenance
  # Deletes tokens that expired or were revoked more than 30 days ago (daily).
  class PurgeTokensJob < ApplicationJob
    queue_as :default

    RETENTION = 30.days

    def perform(at: Time.current)
      cutoff = at - RETENTION
      AuthToken.where("expires_at < :cutoff OR revoked_at < :cutoff", cutoff: cutoff).delete_all
    end
  end
end
