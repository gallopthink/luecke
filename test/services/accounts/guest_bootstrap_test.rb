require "test_helper"

class Accounts::GuestBootstrapTest < ActiveSupport::TestCase
  test "creates a guest user and a guest token whose raw value resolves it" do
    result = nil
    assert_difference [ "User.count", "AuthToken.count" ], 1 do
      result = Accounts::GuestBootstrap.call(client: "web", user_agent: "RSpec")
    end
    user = result.user
    assert user.guest?
    assert_match(/\Ausr_[0-9A-Z]{16}\z/, user.public_id)
    assert result.issued.raw.start_with?("lk_")
    assert_operator result.issued.raw.length, :>=, 46 # lk_ + 43 chars of base64 for 32 bytes

    token = result.issued.record
    assert token.purpose_guest?
    assert_equal "web", token.client
    assert_in_delta AuthToken::GUEST_TTL.from_now.to_f, token.expires_at.to_f, 5
    assert_equal user, Authentication::Resolver.call(bearer: result.issued.raw).user
  end

  test "each call makes a distinct identity" do
    a = Accounts::GuestBootstrap.call
    b = Accounts::GuestBootstrap.call
    refute_equal a.user, b.user
    refute_equal a.issued.raw, b.issued.raw
  end
end
