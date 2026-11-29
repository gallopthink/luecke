require "test_helper"

class Accounts::LogoutTest < ActiveSupport::TestCase
  test "revokes exactly the token in use" do
    token = auth_tokens(:mara)
    other = issue_token(users(:mara))
    Accounts::Logout.call(token: token)
    assert token.reload.revoked?
    refute other.record.reload.revoked?
    assert_equal :invalid_token, Authentication::Resolver.call(bearer: raw_token(:mara)).error
  end

  test "is harmless without a token and idempotent" do
    assert_nil Accounts::Logout.call(token: nil)
    token = auth_tokens(:tom)
    Accounts::Logout.call(token: token)
    stamp = token.reload.revoked_at
    travel 1.hour do
      Accounts::Logout.call(token: token)
    end
    assert_equal stamp.to_f, token.reload.revoked_at.to_f
  end
end

class Accounts::ChangePasswordTest < ActiveSupport::TestCase
  def change(user: users(:mara), current: FixtureTokens::PASSWORD, new: "brand new password 1", keep: nil)
    Accounts::ChangePassword.call(user: user, current_password: current, new_password: new, keep_token: keep)
  end

  test "changes the password and revokes every other token but keeps the current one" do
    keep = auth_tokens(:mara)
    other = issue_token(users(:mara))
    change(keep: keep)
    assert identities(:mara).reload.authenticate("brand new password 1")
    refute identities(:mara).authenticate(FixtureTokens::PASSWORD)
    refute keep.reload.revoked?
    assert other.record.reload.revoked?
  end

  test "the old password must be right" do
    error = assert_raises(AppError) { change(current: "wrong wrong wrong") }
    assert_equal "validation_failed", error.code
    assert_equal [ "wrong" ], error.details[:codes]["current_password"]
    assert identities(:mara).reload.authenticate(FixtureTokens::PASSWORD), "unchanged"
  end

  test "the new password follows the 10..72 byte rule" do
    assert_raises(AppError) { change(new: "short") }
    assert_raises(AppError) { change(new: "x" * 73) }
    assert identities(:mara).reload.authenticate(FixtureTokens::PASSWORD)
  end

  test "guests have no password to change" do
    error = assert_raises(AppError) { change(user: users(:guest_new)) }
    assert_equal "forbidden", error.code
  end
end

class Accounts::PasswordResetTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  def token_for(identity) = identity.generate_token_for(:password_reset)

  test "request enqueues a mail for a known email" do
    assert_enqueued_jobs 1 do
      Accounts::PasswordReset.request(email: "mara@example.org")
    end
  end

  test "request is silent and enqueues nothing for an unknown email (no enumeration)" do
    assert_no_enqueued_jobs do
      assert_nil Accounts::PasswordReset.request(email: "nobody@example.org")
    end
  end

  test "the mail carries a link with a usable token and no secret travels through the job queue" do
    perform_enqueued_jobs { Accounts::PasswordReset.request(email: "mara@example.org") }
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ "Mara@Example.org" ], mail.to
    assert_equal "Passwort für Lücke zurücksetzen", mail.subject
    body = mail.text_part.body.to_s
    assert_match %r{https?://www\.example\.com/passwort/zuruecksetzen/\S+}, body
    token = body[%r{/passwort/zuruecksetzen/(\S+)}, 1]
    assert_equal identities(:mara), Identity.find_by_token_for(:password_reset, token)
  end

  test "confirm sets the password, revokes all tokens and invalidates the link (single use)" do
    token = token_for(identities(:mara))
    Accounts::PasswordReset.confirm(token: token, password: "a completely new secret")
    assert identities(:mara).reload.authenticate("a completely new secret")
    assert auth_tokens(:mara).reload.revoked?
    error = assert_raises(AppError) { Accounts::PasswordReset.confirm(token: token, password: "another new secret!!") }
    assert_equal "validation_failed", error.code
  end

  test "tokens expire after one hour" do
    token = token_for(identities(:mara))
    travel 59.minutes do
      assert Accounts::PasswordReset.valid_token?(token)
    end
    travel 61.minutes do
      refute Accounts::PasswordReset.valid_token?(token)
      error = assert_raises(AppError) { Accounts::PasswordReset.confirm(token: token, password: "a completely new secret") }
      assert_equal [ "invalid" ], error.details[:codes]["token"]
    end
  end

  test "garbage tokens and weak passwords are rejected" do
    assert_raises(AppError) { Accounts::PasswordReset.confirm(token: "garbage", password: "a completely new secret") }
    assert_raises(AppError) { Accounts::PasswordReset.confirm(token: token_for(identities(:mara)), password: "short") }
    assert identities(:mara).reload.authenticate(FixtureTokens::PASSWORD)
  end

  test "a token for one account does not work after the password changed elsewhere" do
    token = token_for(identities(:mara))
    Accounts::ChangePassword.call(user: users(:mara), current_password: FixtureTokens::PASSWORD, new_password: "changed in the meantime")
    refute Accounts::PasswordReset.valid_token?(token)
  end
end
