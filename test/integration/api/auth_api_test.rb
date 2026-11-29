require "test_helper"

class AuthApiTest < ActionDispatch::IntegrationTest
  # ---- guest -------------------------------------------------------------------------------------------

  test "POST /auth/guest creates a guest and a token, conforming to the contract" do
    assert_difference "User.count", 1 do
      api_post "/api/v1/auth/guest"
    end
    assert_response :created
    body = assert_conforms_to_openapi
    assert_equal "guest", body.dig("user", "kind")
    assert_equal "Bearer", body["token_type"]
    assert body["token"].start_with?("lk_")
    assert_nil body["merged"]
    assert_nil body["merge_pending"]
    assert_nil body.dig("user", "email")
    refute body.dig("user", "leaderboard_eligible")
    assert_equal false, body.dig("user", "placement_done")
    assert_nil body.dig("user", "level_estimate")
  end

  test "the returned guest token authenticates GET /me" do
    api_post "/api/v1/auth/guest"
    token = json_body["token"]
    api_get "/api/v1/me", token: token
    assert_response :success
    assert_equal json_body["user"]["id"], json_body["user"]["id"]
    assert_conforms_to_openapi
  end

  test "POST /auth/guest is idempotent for a valid identity and echoes the same token" do
    assert_no_difference "User.count" do
      api_post "/api/v1/auth/guest", token: raw_token(:guest_new)
    end
    assert_response :success
    body = assert_conforms_to_openapi
    assert_equal users(:guest_new).public_id, body.dig("user", "id")
    assert_equal raw_token(:guest_new), body["token"]
  end

  test "POST /auth/guest with an invalid token starts over with a fresh guest" do
    assert_difference "User.count", 1 do
      api_post "/api/v1/auth/guest", token: "lk_invalid"
    end
    assert_response :created
  end

  # ---- signup ------------------------------------------------------------------------------------------

  test "POST /auth/signup promotes the calling guest and keeps all progress" do
    guest = users(:guest_progress)
    assert_no_difference "User.count" do
      api_post "/api/v1/auth/signup", { email: "gast@example.org", password: "a long enough password" }, token: raw_token(:guest_progress)
    end
    assert_response :created
    body = assert_conforms_to_openapi
    assert_equal guest.public_id, body.dig("user", "id")
    assert_equal "registered", body.dig("user", "kind")
    assert_equal "gast@example.org", body.dig("user", "email")
    assert_equal 2, body.dig("user", "points_total")
    assert_nil body["merged"], "sign-up needs no merge"
    refute_equal raw_token(:guest_progress), body["token"]

    api_get "/api/v1/me", token: raw_token(:guest_progress)
    assert_api_error :unauthorized, "invalid_token"
    api_get "/api/v1/me", token: body["token"]
    assert_response :success
  end

  test "POST /auth/signup without a token creates a registered user" do
    assert_difference "User.count", 1 do
      api_post "/api/v1/auth/signup", { email: "frisch@example.org", password: "a long enough password", display_name: "Frisch" }
    end
    assert_response :created
    body = assert_conforms_to_openapi
    assert_equal "Frisch", body.dig("user", "display_name")
    assert body.dig("user", "leaderboard_eligible")
  end

  test "POST /auth/signup while registered is 409 already_registered" do
    api_post "/api/v1/auth/signup", { email: "x@example.org", password: "a long enough password" }, token: raw_token(:mara)
    assert_api_error :conflict, "already_registered"
  end

  test "signup validation errors use the envelope with German field messages" do
    api_post "/api/v1/auth/signup", { email: "kaputt", password: "kurz" }
    error = assert_api_error :unprocessable_entity, "validation_failed"
    assert_equal [ "ist ungültig oder bereits vergeben" ], error.dig("details", "fields", "email")
    assert_match(/zu kurz/, error.dig("details", "fields", "password").first)
  end

  test "duplicate email looks exactly like an invalid one (AC-43)" do
    api_post "/api/v1/auth/signup", { email: "mara@example.org", password: "a long enough password" }
    duplicate = json_body["error"]["details"]
    api_post "/api/v1/auth/signup", { email: "garbage", password: "a long enough password" }
    assert_equal duplicate, json_body["error"]["details"]
  end

  # ---- login -------------------------------------------------------------------------------------------

  test "POST /auth/login returns a session token and the user" do
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: FixtureTokens::PASSWORD }
    assert_response :success
    body = assert_conforms_to_openapi
    assert_equal users(:mara).public_id, body.dig("user", "id")
    assert_equal "Mara@Example.org", body.dig("user", "email")
    assert_nil body["merged"]
    assert_nil body["merge_pending"]
    api_get "/api/v1/me", token: body["token"]
    assert_response :success
  end

  test "login failure is a generic 401 invalid_credentials without WWW-Authenticate noise" do
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: "wrong wrong wrong" }
    error = assert_api_error :unauthorized, "invalid_credentials"
    assert_equal "E-Mail oder Passwort stimmt nicht.", error["message"]
    api_post "/api/v1/auth/login", { email: "ghost@example.org", password: "wrong wrong wrong" }
    assert_equal error["message"], json_body.dig("error", "message")
  end

  test "login as guest with progress, account with progress: merge_pending and nothing moves" do
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: FixtureTokens::PASSWORD }, token: raw_token(:guest_progress)
    assert_response :success
    body = assert_conforms_to_openapi
    assert_equal({ "guest_points" => 2, "account_points" => 3, "guest_attempts" => 3, "account_attempts" => 4 }, body["merge_pending"])
    assert_nil body["merged"]
    assert_equal 3, users(:guest_progress).reload.attempts_count
    assert_equal 3, users(:mara).reload.points_total
  end

  test "login as guest with progress into an empty account merges silently" do
    api_post "/api/v1/auth/login", { email: "tom@example.org", password: FixtureTokens::PASSWORD }, token: raw_token(:guest_progress)
    body = assert_conforms_to_openapi
    assert_equal true, body.dig("merged", "merged")
    assert_equal 3, body.dig("merged", "attempts")
    assert_nil body["merge_pending"]
    assert_equal 2, body.dig("user", "points_total")
  end

  test "login with merge: true merges, merge: false does not" do
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: FixtureTokens::PASSWORD, merge: false }, token: raw_token(:guest_progress)
    assert_nil json_body["merged"]
    assert_nil json_body["merge_pending"]
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: FixtureTokens::PASSWORD, merge: true }, token: raw_token(:guest_progress)
    assert_equal true, json_body.dig("merged", "merged")
    assert_equal 5, json_body.dig("user", "points_total")
  end

  test "merge must be a boolean or null" do
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: FixtureTokens::PASSWORD, merge: "yes" }
    assert_api_error :unprocessable_entity, "validation_failed"
  end

  # ---- merge endpoint ----------------------------------------------------------------------------------

  test "POST /auth/merge confirms a pending merge and is idempotent" do
    api_post "/api/v1/auth/merge", { guest_token: raw_token(:guest_progress), confirm: true }, token: raw_token(:mara)
    assert_response :success
    body = assert_conforms_to_openapi
    assert_equal true, body.dig("merge", "merged")
    assert_equal 3, body.dig("merge", "attempts")
    assert_equal 2, body.dig("merge", "points")
    assert_equal 5, body.dig("user", "points_total")

    api_post "/api/v1/auth/merge", { guest_token: raw_token(:guest_progress) }, token: raw_token(:mara)
    # the guest token is revoked by the merge, so a replay cannot even prove ownership any more
    assert_api_error :unprocessable_entity, "validation_failed"
    assert_equal 5, users(:mara).reload.points_total
  end

  test "POST /auth/merge with confirm false declines and moves nothing" do
    api_post "/api/v1/auth/merge", { guest_token: raw_token(:guest_progress), confirm: false }, token: raw_token(:mara)
    assert_response :success
    body = assert_conforms_to_openapi
    assert_equal false, body.dig("merge", "merged")
    assert_equal 3, users(:mara).reload.points_total
    assert_equal 3, users(:guest_progress).reload.attempts_count
  end

  test "merge needs a registered caller" do
    api_post "/api/v1/auth/merge", { guest_token: raw_token(:guest_progress) }
    assert_api_error :unauthorized, "unauthenticated"
    api_post "/api/v1/auth/merge", { guest_token: raw_token(:guest_new) }, token: raw_token(:guest_progress)
    assert_api_error :forbidden, "forbidden"
  end

  test "merge rejects a guest_token that is not a live guest token" do
    api_post "/api/v1/auth/merge", { guest_token: "lk_nope" }, token: raw_token(:mara)
    assert_api_error :unprocessable_entity, "validation_failed"
    api_post "/api/v1/auth/merge", { guest_token: raw_token(:tom) }, token: raw_token(:mara) # another account's token
    assert_api_error :unprocessable_entity, "validation_failed"
    api_post "/api/v1/auth/merge", {}, token: raw_token(:mara)
    assert_api_error :unprocessable_entity, "validation_failed"
  end

  # ---- logout ------------------------------------------------------------------------------------------

  test "DELETE /auth/session revokes the token" do
    api_delete "/api/v1/auth/session", token: raw_token(:mara)
    assert_response :no_content
    assert_conforms_to_openapi
    api_get "/api/v1/me", token: raw_token(:mara)
    assert_api_error :unauthorized, "invalid_token"
  end

  test "logout without credentials is 401" do
    api_delete "/api/v1/auth/session"
    assert_api_error :unauthorized, "unauthenticated"
  end

  # ---- password reset ----------------------------------------------------------------------------------

  test "password reset request answers 202 for known and unknown emails alike" do
    api_post "/api/v1/auth/password_reset", { email: "mara@example.org" }
    assert_response :accepted
    assert_conforms_to_openapi
    api_post "/api/v1/auth/password_reset", { email: "ghost@example.org" }
    assert_response :accepted
    assert_empty response.body
  end

  test "password reset confirm with a good token sets the password and revokes sessions" do
    token = identities(:mara).generate_token_for(:password_reset)
    api_post "/api/v1/auth/password_reset/confirm", { token: token, password: "a completely new secret" }
    assert_response :no_content
    assert_conforms_to_openapi
    api_get "/api/v1/me", token: raw_token(:mara)
    assert_api_error :unauthorized, "invalid_token"
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: "a completely new secret" }
    assert_response :success
  end

  test "password reset confirm with a bad token is 422" do
    api_post "/api/v1/auth/password_reset/confirm", { token: "zzz", password: "a completely new secret" }
    error = assert_api_error :unprocessable_entity, "validation_failed"
    assert_equal [ "invalid" ], error.dig("details", "codes", "token")
  end
end
