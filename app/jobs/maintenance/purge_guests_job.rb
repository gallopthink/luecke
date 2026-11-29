module Maintenance
  # Daily housekeeping for guest rows (docs/02-architecture.md ADR-5):
  #  * guests without any attempt, last seen > 14 days ago;
  #  * guests WITH progress, last seen > 400 days ago (their token has expired by then);
  #  * merged (retired) guests, 30 days after the merge (they own no rows any more).
  class PurgeGuestsJob < ApplicationJob
    queue_as :default

    IDLE_WITHOUT_PROGRESS = 14.days
    IDLE_WITH_PROGRESS = 400.days
    MERGED_RETENTION = 30.days

    def perform(at: Time.current)
      seen = "COALESCE(users.last_seen_at, users.created_at)"
      candidates = User.guest.where(merged_into_id: nil, attempts_count: 0).where("#{seen} < ?", at - IDLE_WITHOUT_PROGRESS)
                       .or(User.guest.where(merged_into_id: nil).where("attempts_count > 0").where("#{seen} < ?", at - IDLE_WITH_PROGRESS))
                       .or(User.guest.where.not(merged_into_id: nil).where("users.updated_at < ?", at - MERGED_RETENTION))
      candidates.find_each { |user| Accounts::Erase.purge!(user) }
    end
  end
end
