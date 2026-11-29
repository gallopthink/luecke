require "test_helper"

class Accounts::EraseTest < ActiveSupport::TestCase
  def counts
    [ User, Identity, AuthToken, Attempt, AttemptRuleContext, PointsEvent, PointsEventTopic, SessionItem, LearningSession, UserMastery, GroupMembership, ErrorReport ].to_h { |m| [ m.name, m.count ] }
  end

  test "registered users must re-authenticate with their password" do
    blank = assert_raises(AppError) { Accounts::Erase.call(user: users(:mara)) }
    assert_equal "validation_failed", blank.code
    wrong = assert_raises(AppError) { Accounts::Erase.call(user: users(:mara), password: "nope nope nope") }
    assert_equal "invalid_credentials", wrong.code
    assert User.exists?(users(:mara).id)
  end

  test "guests must confirm explicitly" do
    error = assert_raises(AppError) { Accounts::Erase.call(user: users(:guest_new)) }
    assert_equal "validation_failed", error.code
    assert User.exists?(users(:guest_new).id)
  end

  test "erases the account and everything it owns, and only that" do
    before = counts
    Accounts::Erase.call(user: users(:mara), password: FixtureTokens::PASSWORD)
    refute User.exists?(users(:mara).id)
    after = counts
    assert_equal before["User"] - 1, after["User"]
    assert_equal before["Identity"] - 1, after["Identity"]
    assert_equal before["Attempt"] - 4, after["Attempt"]
    assert_equal before["AttemptRuleContext"] - 4, after["AttemptRuleContext"]
    assert_equal before["PointsEvent"] - 3, after["PointsEvent"]
    assert_equal before["PointsEventTopic"] - 3, after["PointsEventTopic"]
    assert_equal before["SessionItem"] - 4, after["SessionItem"]
    assert_equal before["LearningSession"] - 1, after["LearningSession"]
    assert_equal before["UserMastery"] - 2, after["UserMastery"]
    assert_equal before["AuthToken"] - 1, after["AuthToken"]
    assert User.exists?(users(:guest_progress).id), "other users untouched"
    assert_equal 3, Attempt.where(user_id: users(:guest_progress).id).count
  end

  test "a group the user owned passes to the longest-standing member" do
    Accounts::Erase.call(user: users(:mara), password: FixtureTokens::PASSWORD)
    group = friend_groups(:kurs_b1).reload
    assert_equal users(:guest_progress).id, group.owner_id
    assert_equal "owner", group.group_memberships.find_by!(user: users(:guest_progress)).role
  end

  test "an owned group without other members disappears" do
    solo = FriendGroup.create!(name: "Allein", invite_code: FriendGroup.generate_invite_code, owner: users(:tom))
    GroupMembership.create!(friend_group: solo, user: users(:tom), role: "owner", joined_at: Time.current)
    Accounts::Erase.call(user: users(:tom), password: FixtureTokens::PASSWORD)
    refute FriendGroup.exists?(solo.id)
  end

  test "reports by and about the user go; reports reviewed by an admin user survive" do
    mine = ErrorReport.create!(kind: "sentence", exercise: exercises(:dat_1), user: users(:tom), category: "other", reporter_kind: "registered")
    about = ErrorReport.create!(kind: "name", reported_user: users(:tom), user: users(:mara), category: "other", reporter_kind: "registered")
    reviewed = ErrorReport.create!(kind: "sentence", exercise: exercises(:dat_2), user: users(:mara), category: "other",
                                   reporter_kind: "registered", reviewed_by: users(:tom))
    Accounts::Erase.call(user: users(:tom), password: FixtureTokens::PASSWORD)
    refute ErrorReport.exists?(mine.id)
    refute ErrorReport.exists?(about.id)
    assert_nil reviewed.reload.reviewed_by_id
  end

  test "a guest that was merged into an account does not block erasing that account" do
    Accounts::MergeGuest.call(guest: users(:guest_progress), account: users(:mara))
    Accounts::Erase.call(user: users(:mara), password: FixtureTokens::PASSWORD)
    assert_nil users(:guest_progress).reload.merged_into_id
    assert_equal 0, UserMerge.count
  end

  test "a guest can erase itself after confirming" do
    digest = auth_tokens(:guest_progress).token_digest
    Accounts::Erase.call(user: users(:guest_progress), confirmed: true)
    refute User.exists?(users(:guest_progress).id)
    assert_equal 0, AuthToken.where(token_digest: digest).count
  end
end
