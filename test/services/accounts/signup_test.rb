require "test_helper"

class Accounts::SignupTest < ActiveSupport::TestCase
  def signup(**args)
    Accounts::Signup.call(email: "new@example.org", password: "a long enough password", **args)
  end

  test "anonymous sign-up creates a registered user with an identity and a session token" do
    result = nil
    assert_difference [ "User.count", "Identity.count" ], 1 do
      result = signup
    end
    refute result.promoted
    user = result.user
    assert user.registered?
    assert user.registered_at.present?
    assert_equal "new@example.org", user.identity.uid
    assert result.issued.record.purpose_session?
    assert_equal user, Authentication::Resolver.call(bearer: result.issued.raw).user
  end

  test "email is normalised for the key and kept as typed for display" do
    result = signup(email: "  New.Person@Example.ORG ")
    assert_equal "new.person@example.org", result.user.identity.uid
    assert_equal "New.Person@Example.ORG", result.user.identity.email
  end

  test "a guest is promoted in place: same row, same progress, guest token revoked" do
    guest = users(:guest_progress)
    attempts_before = guest.attempts.count
    points_before = guest.points_total
    result = nil
    assert_no_difference "User.count" do
      result = signup(current_user: guest)
    end
    assert result.promoted
    assert_equal guest.id, result.user.id
    assert result.user.registered?
    assert_equal attempts_before, result.user.attempts.count
    assert_equal points_before, result.user.points_total, "totals equal P (AC-41)"
    assert auth_tokens(:guest_progress).reload.revoked?, "guest token revoked"
    assert_equal :invalid_token, Authentication::Resolver.call(bearer: raw_token(:guest_progress)).error
    assert_equal guest, Authentication::Resolver.call(bearer: result.issued.raw).user
  end

  test "a registered caller gets already_registered" do
    error = assert_raises(AppError) { signup(current_user: users(:mara)) }
    assert_equal "already_registered", error.code
    assert_equal 409, error.status
  end

  test "duplicate and invalid emails produce the same generic message (AC-43)" do
    taken = assert_raises(AppError) { signup(email: "mara@example.org") }
    invalid = assert_raises(AppError) { signup(email: "not-an-email") }
    assert_equal taken.details, invalid.details
    assert_equal [ "ist ungültig oder bereits vergeben" ], taken.details[:fields]["email"]
  end

  test "duplicate detection ignores case and surrounding space" do
    error = assert_raises(AppError) { signup(email: " MARA@EXAMPLE.ORG ") }
    assert_equal "validation_failed", error.code
  end

  test "a failed sign-up leaves a promoted guest untouched" do
    guest = users(:guest_new)
    assert_raises(AppError) { signup(email: "mara@example.org", current_user: guest) }
    assert guest.reload.guest?
    refute auth_tokens(:guest_new).reload.revoked?
  end

  test "password must be 10 to 72 BYTES" do
    short = assert_raises(AppError) { signup(password: "123456789") }
    assert_equal [ "ist zu kurz (mindestens 10 Zeichen)" ], short.details[:fields]["password"]
    long = assert_raises(AppError) { signup(password: "a" * 73) }
    assert_match(/zu lang/, long.details[:fields]["password"].first)
    assert signup(password: "a" * 72).user
  end

  test "multi-byte passwords are measured in bytes, not characters" do
    # 37 umlauts = 74 bytes
    error = assert_raises(AppError) { signup(password: "ä" * 37) }
    assert_match(/zu lang/, error.details[:fields]["password"].first)
    assert signup(password: "ä" * 36).user # 72 bytes
  end

  test "no composition rules: a long all-lowercase password is fine (A-10)" do
    assert signup(password: "aaaaaaaaaaaa").user
  end

  test "optional display name is validated and stored with its key" do
    result = signup(display_name: "Lena")
    assert_equal "Lena", result.user.display_name
    assert_equal "lena", result.user.display_name_key

    error = assert_raises(AppError) { signup(email: "x@example.org", display_name: "Mara") }
    assert_equal [ "taken" ], error.details[:codes]["display_name"]
  end

  test "the password is stored as a bcrypt digest, never in clear" do
    result = signup
    digest = result.user.identity.password_digest
    assert digest.start_with?("$2")
    refute_includes digest, "a long enough password"
  end

  test "a race on the unique identity index becomes the generic validation error" do
    Identity.stub :exists?, false do
      error = assert_raises(AppError) { signup(email: "mara@example.org") }
      assert_equal "validation_failed", error.code
    end
  end
end
