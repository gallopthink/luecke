require "test_helper"

class PurgeJobsTest < ActiveSupport::TestCase
  test "idle guests without progress go after 14 days, active ones stay" do
    old = create_guest(last_seen_at: 15.days.ago)
    fresh = create_guest(last_seen_at: 13.days.ago)
    Maintenance::PurgeGuestsJob.perform_now
    refute User.exists?(old.id)
    assert User.exists?(fresh.id)
  end

  test "guests with progress stay until 400 days idle" do
    keep = create_guest(attempts: 1, last_seen_at: 399.days.ago)
    drop = create_guest(attempts: 1, last_seen_at: 401.days.ago)
    Maintenance::PurgeGuestsJob.perform_now
    assert User.exists?(keep.id)
    refute User.exists?(drop.id)
  end

  test "registered users are never purged" do
    user = users(:mara)
    user.update_columns(last_seen_at: 2.years.ago)
    Maintenance::PurgeGuestsJob.perform_now
    assert User.exists?(user.id)
  end

  test "retired merged guests go 30 days after the merge" do
    guest = create_guest
    guest.update_columns(merged_into_id: users(:mara).id, updated_at: 31.days.ago)
    Maintenance::PurgeGuestsJob.perform_now
    refute User.exists?(guest.id)
  end

  test "tokens expired or revoked more than 30 days ago are deleted" do
    user = create_guest
    old_expired = issue_token(user).record
    old_expired.update_columns(expires_at: 31.days.ago)
    old_revoked = issue_token(user).record
    old_revoked.update_columns(revoked_at: 31.days.ago)
    recent = issue_token(user).record
    recent.update_columns(revoked_at: 2.days.ago)
    Maintenance::PurgeTokensJob.perform_now
    refute AuthToken.exists?(old_expired.id)
    refute AuthToken.exists?(old_revoked.id)
    assert AuthToken.exists?(recent.id)
  end
end
