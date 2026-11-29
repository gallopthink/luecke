require "test_helper"

class Authentication::ResolverTest < ActiveSupport::TestCase
  def resolve(**args) = Authentication::Resolver.call(**args)

  test "no credentials is anonymous" do
    result = resolve
    assert result.anonymous?
    assert_nil result.user
    assert_nil result.error
  end

  test "a valid bearer token resolves its user" do
    result = resolve(bearer: raw_token(:mara))
    assert_equal users(:mara), result.user
    assert_equal :bearer, result.source
    assert_equal auth_tokens(:mara), result.token
  end

  test "a valid cookie token resolves its user" do
    result = resolve(cookie: raw_token(:guest_progress))
    assert_equal users(:guest_progress), result.user
    assert_equal :cookie, result.source
  end

  test "bearer wins over the cookie" do
    result = resolve(bearer: raw_token(:mara), cookie: raw_token(:tom))
    assert_equal users(:mara), result.user
  end

  test "an invalid bearer does not fall back to a valid cookie" do
    result = resolve(bearer: "lk_nonsense", cookie: raw_token(:tom))
    assert result.invalid?
    assert_equal :invalid_token, result.error
    assert_nil result.user
  end

  test "unknown, expired and revoked tokens are invalid_token" do
    %w[lk_unknown_token_value].push(raw_token(:expired), raw_token(:revoked)).each do |raw|
      result = resolve(bearer: raw)
      assert_equal :invalid_token, result.error, raw
    end
  end

  test "tokens without the lk_ prefix are rejected without a lookup" do
    assert_equal :invalid_token, resolve(bearer: "plain").error
    assert_equal :invalid_token, resolve(bearer: "lk_#{'a' * 200}").error
  end

  test "the raw token is never stored, only its digest" do
    assert_equal 64, auth_tokens(:mara).token_digest.length
    refute_includes AuthToken.pluck(:token_digest), raw_token(:mara)
  end

  test "a retired (merged) guest cannot authenticate even with a live token" do
    guest = users(:guest_new)
    guest.update!(merged_into_id: users(:mara).id)
    assert_equal :invalid_token, resolve(bearer: raw_token(:guest_new)).error
  end

  test "bearer_from_header parses the scheme case-insensitively and ignores other schemes" do
    assert_equal "lk_x", Authentication::Resolver.bearer_from_header("Bearer lk_x")
    assert_equal "lk_x", Authentication::Resolver.bearer_from_header("bearer   lk_x ")
    assert_nil Authentication::Resolver.bearer_from_header("Basic abc")
    assert_nil Authentication::Resolver.bearer_from_header(nil)
    assert_nil Authentication::Resolver.bearer_from_header("Bearer")
  end

  test "sliding expiry is refreshed at most once a day" do
    token = auth_tokens(:mara)
    token.update_columns(last_used_at: 2.days.ago, expires_at: 10.days.from_now)
    resolve(bearer: raw_token(:mara))
    token.reload
    assert_in_delta AuthToken::SESSION_TTL.from_now.to_f, token.expires_at.to_f, 5
    assert_in_delta Time.current.to_f, token.last_used_at.to_f, 5

    stamp = token.last_used_at
    resolve(bearer: raw_token(:mara))
    assert_equal stamp.to_f, token.reload.last_used_at.to_f, "second call on the same day must not write"
  end

  test "guest tokens slide by 400 days" do
    token = auth_tokens(:guest_new)
    token.update_columns(last_used_at: 3.days.ago)
    resolve(bearer: raw_token(:guest_new))
    assert_in_delta AuthToken::GUEST_TTL.from_now.to_f, token.reload.expires_at.to_f, 5
  end

  test "last_seen_at is touched at most every 10 minutes" do
    user = users(:tom)
    user.update_columns(last_seen_at: 1.hour.ago)
    resolve(bearer: raw_token(:tom))
    first = user.reload.last_seen_at
    assert_in_delta Time.current.to_f, first.to_f, 5
    travel 5.minutes do
      resolve(bearer: raw_token(:tom))
      assert_equal first.to_f, user.reload.last_seen_at.to_f
    end
    travel 11.minutes do
      resolve(bearer: raw_token(:tom))
      assert_operator user.reload.last_seen_at, :>, first
    end
  end
end
