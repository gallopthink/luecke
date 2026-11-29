require "test_helper"

# Throttles of docs/api-contract.md 0.3 (rack-attack, in-memory counters, reset before every test).
class RateLimitTest < ActionDispatch::IntegrationTest
  # Every counter window (minute, 5 and 10 minutes, hour, day) is aligned to the clock; a test that starts a few seconds before a
  # boundary would split its requests over two windows and flake. Pin the clock to the middle of today's window instead.
  setup do
    @window_start = Time.current.utc.beginning_of_day + 12.hours
    travel_to(@window_start + 10.minutes + 30.seconds)
  end

  def hit(count, &block) = count.times { block.call }

  def assert_throttled(retry_hint: true)
    error = assert_api_error 429, "rate_limited"
    assert_equal "Zu viele Anfragen. Versuche es gleich noch einmal.", error["message"]
    assert_operator response.headers["Retry-After"].to_i, :>, 0, "Retry-After header" if retry_hint
    assert_equal response.headers["Retry-After"].to_i, error.dig("details", "retry_after")
    error
  end

  def remote(ip) = { "REMOTE_ADDR" => ip }

  # ---- login: IP+email, never email alone -------------------------------------------------------------------

  test "login: 5 per minute per IP+email, then 429 with Retry-After" do
    hit(5) { api_post "/api/v1/auth/login", { email: "mara@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.1") }
    assert_response :unauthorized
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.1")
    assert_throttled
  end

  test "hammering one email from one IP does not lock the victim out from another IP (no lock-out DoS)" do
    hit(6) { api_post "/api/v1/auth/login", { email: "mara@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.2") }
    assert_response 429
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: FixtureTokens::PASSWORD }, headers: remote("10.9.9.9")
    assert_response :success
  end

  test "login: a different email from the same IP has its own IP+email bucket" do
    hit(6) { api_post "/api/v1/auth/login", { email: "a@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.3") }
    assert_response 429
    api_post "/api/v1/auth/login", { email: "b@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.3")
    assert_response :unauthorized
  end

  test "login: the IP alone is capped at 30 per minute across emails" do
    30.times { |i| api_post "/api/v1/auth/login", { email: "user#{i}@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.4") }
    assert_response :unauthorized
    api_post "/api/v1/auth/login", { email: "another@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.4")
    assert_throttled
  end

  test "login: 20 per hour per IP+email" do
    19.times do |i|
      travel_to(@window_start + (i * 3).minutes + 5.seconds)
      api_post "/api/v1/auth/login", { email: "slow@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.5")
      assert_response :unauthorized
    end
    travel_to(@window_start + 57.minutes)
    api_post "/api/v1/auth/login", { email: "slow@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.5")
    assert_response :unauthorized # 20th
    api_post "/api/v1/auth/login", { email: "slow@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.5")
    assert_throttled
  end

  test "the login email key is normalised so case tricks do not mint buckets" do
    5.times { |i| api_post "/api/v1/auth/login", { email: "Mara@Example.ORG#{' ' * i}", password: "x" * 12 }, headers: remote("10.1.1.6") }
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: "x" * 12 }, headers: remote("10.1.1.6")
    assert_throttled
  end

  test "HTML login form is throttled by the same buckets" do
    5.times { post "/anmelden", params: { email: "mara@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.7") }
    post "/anmelden", params: { email: "mara@example.org", password: "wrong wrong wrong" }, headers: remote("10.1.1.7")
    assert_response 429
    assert_equal "text/plain", response.media_type
    assert_predicate response.headers["Retry-After"], :present?
  end

  # ---- signup, password reset, guest -----------------------------------------------------------------------

  test "signup: 10 per hour per IP" do
    10.times { |i| api_post "/api/v1/auth/signup", { email: "s#{i}@example.org", password: "a long enough password" }, headers: remote("10.2.2.1") }
    assert_response :created
    api_post "/api/v1/auth/signup", { email: "s11@example.org", password: "a long enough password" }, headers: remote("10.2.2.1")
    assert_throttled
  end

  test "password reset: 3 per hour per IP+email, 10 per hour per IP, always 202 until throttled" do
    3.times { api_post "/api/v1/auth/password_reset", { email: "mara@example.org" }, headers: remote("10.3.3.1") }
    assert_response :accepted
    api_post "/api/v1/auth/password_reset", { email: "mara@example.org" }, headers: remote("10.3.3.1")
    assert_throttled

    9.times { |i| api_post "/api/v1/auth/password_reset", { email: "other#{i}@example.org" }, headers: remote("10.3.3.2") }
    api_post "/api/v1/auth/password_reset", { email: "other9@example.org" }, headers: remote("10.3.3.2")
    assert_response :accepted # 10th
    api_post "/api/v1/auth/password_reset", { email: "other10@example.org" }, headers: remote("10.3.3.2")
    assert_throttled
  end

  test "guest bootstrap: 120 per hour per IP, but only creations count" do
    120.times { api_post "/api/v1/auth/guest", nil, headers: remote("10.4.4.1") }
    assert_response :created
    api_post "/api/v1/auth/guest", nil, headers: remote("10.4.4.1")
    assert_throttled
    # Existing identities are unaffected by the guest-creation bucket
    api_post "/api/v1/auth/guest", nil, token: raw_token(:guest_new), headers: remote("10.4.4.1")
    assert_response :success
    api_get "/api/v1/me", token: raw_token(:mara), headers: remote("10.4.4.1")
    assert_response :success
  end

  test "guest bootstrap: the implicit guest of POST /runden shares the IP bucket" do
    120.times { api_post "/api/v1/auth/guest", nil, headers: remote("10.4.4.2") }
    post "/runden", headers: remote("10.4.4.2")
    assert_response 429
  end

  test "the global guest-creation ceiling only alerts, it never blocks" do
    ClimateControl.modify(GUEST_CEILING_PER_HOUR: "3") do
      logged = []
      Rails.logger.stub :warn, ->(msg) { logged << msg } do
        6.times { |i| api_post "/api/v1/auth/guest", nil, headers: remote("10.5.5.#{i + 1}") }
      end
      assert_response :created, "never a 429 for the ceiling"
      assert logged.any? { |m| m.to_s.include?("ceiling") }, "alert is logged"
    end
  end

  # ---- general limit: valid tokens only ----------------------------------------------------------------------

  test "general API limit is 300 per 5 minutes per valid token" do
    300.times { api_get "/api/v1/me", token: raw_token(:mara), headers: remote("10.6.6.1") }
    assert_response :success
    api_get "/api/v1/me", token: raw_token(:mara), headers: remote("10.6.6.1")
    assert_throttled
    api_get "/api/v1/me", token: raw_token(:tom), headers: remote("10.6.6.1")
    assert_response :success, "another token has its own bucket"
  end

  test "random bearer strings cannot mint buckets: they all share the IP bucket" do
    300.times { |i| api_get "/api/v1/me", token: "lk_random#{i}", headers: remote("10.6.6.2") }
    api_get "/api/v1/me", token: "lk_yetanother", headers: remote("10.6.6.2")
    assert_throttled
  end

  test "counters reset after the window" do
    5.times { api_post "/api/v1/auth/login", { email: "mara@example.org", password: "wrong wrong wrong" }, headers: remote("10.6.6.3") }
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: "wrong wrong wrong" }, headers: remote("10.6.6.3")
    assert_response 429
    travel_to(@window_start + 11.minutes + 5.seconds)
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: "wrong wrong wrong" }, headers: remote("10.6.6.3")
    assert_response :unauthorized
  end

  # ---- per-user limits -----------------------------------------------------------------------------------------

  test "display name changes: 10 per day per user" do
    10.times { |i| api_patch "/api/v1/me", { display_name: "Tom#{i}x" }, token: raw_token(:tom) }
    assert_response :success
    api_patch "/api/v1/me", { display_name: "Tom11x" }, token: raw_token(:tom)
    assert_throttled
  end

  test "answer: 120 per minute per user, report: 20 per hour per user" do
    120.times { api_post "/api/v1/items/itm_ABCDEFGHIJKL/answer", { answer: "x" }, token: raw_token(:mara) }
    api_post "/api/v1/items/itm_ABCDEFGHIJKL/answer", { answer: "x" }, token: raw_token(:mara)
    assert_throttled
    api_post "/api/v1/items/itm_ABCDEFGHIJKL/answer", { answer: "x" }, token: raw_token(:tom)
    assert_response :not_found, "another user is unaffected (the item id does not exist)"

    20.times { api_post "/api/v1/items/itm_ABCDEFGHIJKL/report", { category: "other" }, token: raw_token(:tom) }
    api_post "/api/v1/items/itm_ABCDEFGHIJKL/report", { category: "other" }, token: raw_token(:tom)
    assert_throttled
  end

  test "groups: create 10 per day, join 10 per 10 minutes per user and 30 per 10 minutes per IP" do
    10.times { api_post "/api/v1/groups", { name: "G" }, token: raw_token(:mara) }
    api_post "/api/v1/groups", { name: "G" }, token: raw_token(:mara)
    assert_throttled

    10.times { api_post "/api/v1/groups/join", { invite_code: "K7M2QX9R" }, token: raw_token(:mara), headers: remote("10.7.7.1") }
    api_post "/api/v1/groups/join", { invite_code: "K7M2QX9R" }, token: raw_token(:mara), headers: remote("10.7.7.1")
    assert_throttled

    # Each request comes from a different user, so only the IP bucket can fill up.
    tokens = Array.new(31) { issue_token(create_guest).raw }
    tokens.first(30).each { |t| api_post "/api/v1/groups/join", { invite_code: "AAAAAAAA" }, token: t, headers: remote("10.7.7.2") }
    api_post "/api/v1/groups/join", { invite_code: "BBBBBBBB" }, token: tokens.last, headers: remote("10.7.7.2")
    assert_response 429, "IP bucket applies across users"
  end

  test "group tools 30/hour, name reports 10/day" do
    30.times { api_delete "/api/v1/groups/grp_ABCDEFGHIJKL/members/usr_ABCDEFGHIJKL", nil, token: raw_token(:mara) }
    api_delete "/api/v1/groups/grp_ABCDEFGHIJKL/members/usr_ABCDEFGHIJKL", nil, token: raw_token(:mara)
    assert_throttled

    10.times { api_post "/api/v1/users/usr_ABCDEFGHIJKL/report", { category: "other" }, token: raw_token(:tom) }
    api_post "/api/v1/users/usr_ABCDEFGHIJKL/report", { category: "other" }, token: raw_token(:tom)
    assert_throttled
  end

  test "re-authentication endpoints (change password, delete) are limited to 10 per hour per user" do
    10.times { api_patch "/api/v1/me/password", { current_password: "wrong wrong wrong", new_password: "irrelevant password" }, token: raw_token(:mara) }
    api_patch "/api/v1/me/password", { current_password: "wrong wrong wrong", new_password: "irrelevant password" }, token: raw_token(:mara)
    assert_throttled
  end

  # ---- client IP source ----------------------------------------------------------------------------------------

  test "with a trusted proxy header configured, X-Forwarded-For cannot be used to dodge the throttle" do
    config = Rails.configuration.x
    original = [ config.client_ip_header, config.trusted_proxy ]
    config.client_ip_header = "Fly-Client-IP"
    config.trusted_proxy = true
    begin
      headers = ->(i) { remote("198.51.100.50").merge("Fly-Client-IP" => "203.0.113.200", "X-Forwarded-For" => "192.0.2.#{i}") }
      5.times { |i| api_post "/api/v1/auth/login", { email: "spoof@example.org", password: "x" * 12 }, headers: headers.call(i) }
      api_post "/api/v1/auth/login", { email: "spoof@example.org", password: "x" * 12 }, headers: headers.call(99)
      assert_throttled
    ensure
      config.client_ip_header, config.trusted_proxy = original
    end
  end

  test "with TRUSTED_PROXY=1 the configured header decides the client IP (first hop)" do
    config = Rails.configuration.x
    original = [ config.client_ip_header, config.trusted_proxy ]
    config.client_ip_header = "Fly-Client-IP"
    config.trusted_proxy = true
    begin
      5.times { api_post "/api/v1/auth/login", { email: "fly@example.org", password: "x" * 12 }, headers: remote("10.8.8.2").merge("Fly-Client-IP" => "198.51.100.7") }
      # same IP header, different socket address: still the same bucket
      api_post "/api/v1/auth/login", { email: "fly@example.org", password: "x" * 12 }, headers: remote("10.8.8.3").merge("Fly-Client-IP" => "198.51.100.7")
      assert_throttled
      # different client IP: fresh bucket
      api_post "/api/v1/auth/login", { email: "fly@example.org", password: "x" * 12 }, headers: remote("10.8.8.2").merge("Fly-Client-IP" => "198.51.100.8")
      assert_response :unauthorized
    ensure
      config.client_ip_header, config.trusted_proxy = original
    end
  end

  test "with TRUSTED_PROXY=1 a garbage header value falls back to the socket address" do
    config = Rails.configuration.x
    original = [ config.client_ip_header, config.trusted_proxy ]
    config.client_ip_header = "X-Forwarded-For"
    config.trusted_proxy = true
    begin
      identity = Throttling::RequestIdentity
      req = Rack::Attack::Request.new(Rack::MockRequest.env_for("/api/v1/me", "REMOTE_ADDR" => "192.0.2.9", "HTTP_X_FORWARDED_FOR" => "not-an-ip, 1.2.3.4"))
      assert_equal "192.0.2.9", identity.for(req).ip
      req = Rack::Attack::Request.new(Rack::MockRequest.env_for("/api/v1/me", "REMOTE_ADDR" => "192.0.2.9", "HTTP_X_FORWARDED_FOR" => "198.51.100.20, 10.0.0.1"))
      assert_equal "198.51.100.20", identity.for(req).ip
    ensure
      config.client_ip_header, config.trusted_proxy = original
    end
  end

  test "RACK_ATTACK_ENABLED switch exists" do
    assert Rack::Attack.enabled
  end
end
