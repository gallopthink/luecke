require "test_helper"

class Accounts::LoginTest < ActiveSupport::TestCase
  def login(email: "mara@example.org", password: FixtureTokens::PASSWORD, **args)
    Accounts::Login.call(email: email, password: password, **args)
  end

  test "valid credentials issue a session token for the account" do
    result = login
    assert_equal users(:mara), result.user
    assert result.issued.record.purpose_session?
    assert_equal users(:mara), Authentication::Resolver.call(bearer: result.issued.raw).user
    assert_nil result.merged
    assert_nil result.merge_pending
    assert identities(:mara).reload.last_login_at.present?
  end

  test "email is matched case-insensitively" do
    assert_equal users(:mara), login(email: " MARA@example.ORG ").user
  end

  test "wrong password and unknown email give the same error" do
    wrong = assert_raises(AppError) { login(password: "not the password") }
    unknown = assert_raises(AppError) { login(email: "nobody@example.org") }
    assert_equal "invalid_credentials", wrong.code
    assert_equal wrong.message, unknown.message
    assert_equal 401, wrong.status
  end

  test "unknown emails still pay for a bcrypt comparison (timing)" do
    calls = 0
    original = BCrypt::Password.instance_method(:is_password?)
    BCrypt::Password.send(:define_method, :is_password?) { |*a| calls += 1; original.bind(self).call(*a) }
    begin
      assert_raises(AppError) { login(email: "nobody@example.org") }
    ensure
      BCrypt::Password.send(:define_method, :is_password?, original)
    end
    assert_equal 1, calls
  end

  test "passwords over 72 bytes are rejected, not truncated" do
    assert_raises(AppError) { login(password: FixtureTokens::PASSWORD + ("x" * 80)) }
  end

  test "a guest without progress logs in plainly and nothing moves" do
    guest = users(:guest_new)
    result = login(current_user: guest)
    assert_nil result.merged
    assert_nil result.merge_pending
    assert_equal 0, UserMerge.count
    assert guest.reload.merged_into_id.nil?
    refute auth_tokens(:guest_new).reload.revoked?, "an unmerged guest stays untouched"
  end

  test "guest with progress and account WITHOUT progress: silent merge, guest retired" do
    guest = users(:guest_progress)
    result = login(email: "tom@example.org", current_user: guest)
    assert result.merged.merged
    assert_equal 3, result.merged.attempts
    assert_nil result.merge_pending
    assert_equal users(:tom), result.user
    assert_equal 3, result.user.attempts_count
    assert_equal 2, result.user.points_total
    assert_equal users(:tom).id, guest.reload.merged_into_id
    assert auth_tokens(:guest_progress).reload.revoked?
  end

  test "BOTH have progress: login succeeds, merge_pending carries the numbers, nothing moves" do
    guest = users(:guest_progress)
    result = login(current_user: guest)
    assert_nil result.merged
    assert_equal({ guest_points: 2, account_points: 3, guest_attempts: 3, account_attempts: 4 }, result.merge_pending)
    assert_equal guest, result.guest
    assert_equal 0, UserMerge.count
    assert_equal 3, guest.attempts.count
    assert_equal 4, users(:mara).attempts.count
    refute auth_tokens(:guest_progress).reload.revoked?, "guest token stays valid while the decision is pending"
  end

  test "merge: true merges immediately even when both have progress" do
    result = login(current_user: users(:guest_progress), merge: true)
    assert result.merged.merged
    assert_nil result.merge_pending
    assert_equal 7, users(:mara).reload.attempts_count
    assert_equal 5, users(:mara).points_total
  end

  test "merge: false logs in without touching the guest" do
    result = login(current_user: users(:guest_progress), merge: false)
    assert_nil result.merged
    assert_nil result.merge_pending
    assert_equal 0, UserMerge.count
    refute auth_tokens(:guest_progress).reload.revoked?
    assert_equal 4, users(:mara).reload.attempts_count
  end

  test "a registered current user is never merged" do
    result = login(email: "tom@example.org", current_user: users(:mara))
    assert_nil result.merged
    assert_nil result.merge_pending
  end

  test "an unknown password never merges anything" do
    assert_raises(AppError) { login(password: "wrong wrong wrong", current_user: users(:guest_progress), merge: true) }
    assert_equal 0, UserMerge.count
  end
end
