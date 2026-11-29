require "test_helper"

# The error envelope of docs/api-contract.md 0.1 and the request guards of the base controller.
class ErrorsAndGuardsTest < ActionDispatch::IntegrationTest
  test "malformed JSON is 400 bad_request in the envelope" do
    post "/api/v1/auth/login", params: "{not json", headers: api_headers
    assert_api_error :bad_request, "bad_request"
  end

  test "a non-JSON body is 415 unsupported_media_type" do
    post "/api/v1/auth/login", params: "email=a&password=b", headers: { "CONTENT_TYPE" => "application/x-www-form-urlencoded", "ACCEPT" => "application/json" }
    assert_api_error :unsupported_media_type, "unsupported_media_type"
  end

  test "a body over 16 KB is 413 payload_too_large" do
    api_post "/api/v1/auth/login", { email: "a@example.org", password: "x" * 20_000 }
    assert_api_error 413, "payload_too_large"
  end

  test "unknown routes under /api answer the JSON envelope, not HTML" do
    api_get "/api/v1/does/not/exist"
    assert_api_error :not_found, "not_found"
    get "/api/nope", headers: { "ACCEPT" => "application/json" }
    assert_api_error :not_found, "not_found"
  end

  test "every error carries the request id of the response header" do
    api_get "/api/v1/me"
    assert_predicate response.headers["X-Request-Id"], :present?
    assert_equal response.headers["X-Request-Id"], json_body.dig("error", "request_id")
  end

  test "error messages are German" do
    api_get "/api/v1/me"
    assert_equal "Bitte starte zuerst.", json_body.dig("error", "message")
  end

  test "an unexpected exception becomes a 500 internal_error without leaking a stack trace" do
    Accounts::GuestBootstrap.stub :call, ->(**) { raise "database exploded" } do
      api_post "/api/v1/auth/guest"
    end
    error = assert_api_error :internal_server_error, "internal_error"
    assert_equal "Etwas ist schiefgelaufen.", error["message"]
    refute_includes response.body, "backtrace"
  end

  test "validation errors carry per-field arrays" do
    api_post "/api/v1/auth/signup", { email: "", password: "" }
    error = assert_api_error :unprocessable_entity, "validation_failed"
    assert_kind_of Hash, error.dig("details", "fields")
    assert_kind_of Array, error.dig("details", "fields", "email")
  end

  test "AppError catalogue covers every code of the contract with the right status" do
    expected = { "bad_request" => 400, "unauthenticated" => 401, "invalid_token" => 401, "invalid_credentials" => 401, "forbidden" => 403,
                 "csrf_failed" => 403, "name_locked" => 403, "display_name_required" => 403, "not_found" => 404, "invalid_invite_code" => 404,
                 "session_in_progress" => 409, "session_completed" => 409, "session_not_completed" => 409, "already_answered" => 409,
                 "already_registered" => 409, "already_member" => 409, "not_flagged" => 409, "payload_too_large" => 413,
                 "unsupported_media_type" => 415, "validation_failed" => 422, "empty_answer" => 422, "rate_limited" => 429,
                 "internal_error" => 500, "pool_empty" => 503, "service_unavailable" => 503 }
    expected.each do |code, status|
      error = AppError.new(code)
      assert_equal status, error.status, code
      assert error.message.present? && error.message !~ /translation missing/i, "German message for #{code}"
    end
    assert_raises(ArgumentError) { AppError.new("made_up") }
  end

  # ---- CSRF ------------------------------------------------------------------------------------------------

  test "bearer callers need no CSRF token" do
    with_forgery_protection do
      api_patch "/api/v1/me", { display_name: "Tommy" }, token: raw_token(:tom)
      assert_response :success
    end
  end

  test "cookie callers need X-CSRF-Token on unsafe requests: 403 csrf_failed without it" do
    with_forgery_protection do
      page_token = sign_in_with_cookie
      patch "/api/v1/me", params: { display_name: "Tommy" }.to_json, headers: api_headers
      assert_api_error :forbidden, "csrf_failed"
      assert_nil users(:tom).reload.display_name

      patch "/api/v1/me", params: { display_name: "Tommy" }.to_json, headers: api_headers(nil, "X-CSRF-Token" => "forged")
      assert_api_error :forbidden, "csrf_failed"

      patch "/api/v1/me", params: { display_name: "Tommy" }.to_json, headers: api_headers(nil, "X-CSRF-Token" => page_token)
      assert_response :success
      assert_equal "Tommy", users(:tom).reload.display_name
    end
  end

  test "safe cookie requests need no CSRF token" do
    with_forgery_protection do
      sign_in_with_cookie
      get "/api/v1/me", headers: api_headers
      assert_response :success
    end
  end

  test "an invalid bearer next to a valid cookie is still 401 (bearer wins, no fallback)" do
    with_forgery_protection do
      sign_in_with_cookie
      get "/api/v1/me", headers: api_headers("lk_forged")
      assert_api_error :unauthorized, "invalid_token"
    end
  end

  private

  # Signs tom in through the HTML form (which sets the lucke_token cookie) and returns a CSRF token of the session.
  def sign_in_with_cookie
    token = csrf_token_from_page("/anmelden")
    post "/anmelden", params: { email: "tom@example.org", password: FixtureTokens::PASSWORD, authenticity_token: token }
    assert_response :redirect
    csrf_token_from_page("/anmelden")
  end
end
