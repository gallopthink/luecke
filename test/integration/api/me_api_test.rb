require "test_helper"

class MeApiTest < ActionDispatch::IntegrationTest
  test "GET /me needs credentials" do
    api_get "/api/v1/me"
    error = assert_api_error :unauthorized, "unauthenticated"
    assert_equal "Bitte starte zuerst.", error["message"]
    assert_equal "Bearer", response.headers["WWW-Authenticate"]
  end

  test "GET /me with a bad token is invalid_token with a WWW-Authenticate challenge (AC-44)" do
    api_get "/api/v1/me", token: "lk_bogus"
    assert_api_error :unauthorized, "invalid_token"
    assert_equal 'Bearer error="invalid_token"', response.headers["WWW-Authenticate"]
  end

  test "expired and revoked tokens are invalid_token" do
    api_get "/api/v1/me", token: raw_token(:expired)
    assert_api_error :unauthorized, "invalid_token"
    api_get "/api/v1/me", token: raw_token(:revoked)
    assert_api_error :unauthorized, "invalid_token"
  end

  test "GET /me for a registered user conforms and exposes the email" do
    api_get "/api/v1/me", token: raw_token(:mara)
    assert_response :success
    user = assert_conforms_to_openapi["user"]
    assert_equal "Mara@Example.org", user["email"]
    assert_equal "Mara", user["display_name"]
    assert_equal true, user["leaderboard_eligible"]
    assert_equal "user", user["role"]
    assert_nil user["level_estimate"], "level hidden until placement is reliable (20 attempts)"
    assert_equal false, user["placement_done"]
  end

  test "the level estimate appears once placement is done" do
    users(:mara).update!(attempts_count: 20, level_estimate: "B1")
    api_get "/api/v1/me", token: raw_token(:mara)
    assert_equal "B1", json_body.dig("user", "level_estimate")
    assert_equal true, json_body.dig("user", "placement_done")
  end

  test "responses are never cacheable" do
    api_get "/api/v1/me", token: raw_token(:mara)
    assert_equal "no-store", response.headers["Cache-Control"]
  end

  test "bearer and cookie callers are served identically (AC-44)" do
    # Obtain the web cookie through the HTML sign-in, then call the API with the cookie only.
    post "/anmelden", params: { email: "mara@example.org", password: FixtureTokens::PASSWORD }
    assert_response :redirect
    get "/api/v1/me", headers: { "ACCEPT" => "application/json" }
    assert_response :success
    cookie_user = json_body["user"]
    api_get "/api/v1/me", token: raw_token(:mara)
    assert_equal cookie_user, json_body["user"]
  end

  # ---- PATCH /me -----------------------------------------------------------------------------------------

  test "PATCH /me sets the display name" do
    api_patch "/api/v1/me", { display_name: "Tommy" }, token: raw_token(:tom)
    assert_response :success
    body = assert_conforms_to_openapi
    assert_equal "Tommy", body.dig("user", "display_name")
    assert_equal true, body.dig("user", "leaderboard_eligible")
  end

  test "PATCH /me reports taken, not_allowed and length as machine codes next to German texts" do
    api_patch "/api/v1/me", { display_name: "MARA" }, token: raw_token(:tom)
    error = assert_api_error :unprocessable_entity, "validation_failed"
    assert_equal [ "taken" ], error.dig("details", "codes", "display_name")
    assert_equal [ "ist schon vergeben" ], error.dig("details", "fields", "display_name")

    api_patch "/api/v1/me", { display_name: "x" }, token: raw_token(:tom)
    assert_equal [ "length" ], json_body.dig("error", "details", "codes", "display_name")
    api_patch "/api/v1/me", { display_name: "mail@me.de" }, token: raw_token(:tom)
    assert_equal [ "not_allowed" ], json_body.dig("error", "details", "codes", "display_name")
    api_patch "/api/v1/me", {}, token: raw_token(:tom)
    assert_api_error :unprocessable_entity, "validation_failed"
  end

  test "a locked name cannot be changed (403 name_locked)" do
    users(:mara).update!(name_locked: true)
    api_patch "/api/v1/me", { display_name: "Anders" }, token: raw_token(:mara)
    assert_api_error :forbidden, "name_locked"
    assert_equal "Mara", users(:mara).reload.display_name
  end

  # ---- DELETE /me ----------------------------------------------------------------------------------------

  test "DELETE /me for a registered user needs the password" do
    api_delete "/api/v1/me", {}, token: raw_token(:mara)
    assert_api_error :unprocessable_entity, "validation_failed"
    api_delete "/api/v1/me", { password: "wrong wrong wrong" }, token: raw_token(:mara)
    assert_api_error :unauthorized, "invalid_credentials"
    assert User.exists?(users(:mara).id)

    id = users(:mara).id
    api_delete "/api/v1/me", { password: FixtureTokens::PASSWORD }, token: raw_token(:mara)
    assert_response :no_content
    assert_conforms_to_openapi
    refute User.exists?(id)
    api_get "/api/v1/me", token: raw_token(:mara)
    assert_api_error :unauthorized, "invalid_token"
  end

  test "DELETE /me for a guest needs X-Confirm-Delete: true" do
    id = users(:guest_new).id
    api_delete "/api/v1/me", nil, token: raw_token(:guest_new)
    assert_api_error :unprocessable_entity, "validation_failed"
    api_delete "/api/v1/me", nil, token: raw_token(:guest_new), headers: { "X-Confirm-Delete" => "true" }
    assert_response :no_content
    refute User.exists?(id)
  end

  # ---- PATCH /me/password ----------------------------------------------------------------------------------

  test "PATCH /me/password changes the password, keeps this token, revokes the others" do
    other = issue_token(users(:mara))
    api_patch "/api/v1/me/password", { current_password: FixtureTokens::PASSWORD, new_password: "new password for mara" }, token: raw_token(:mara)
    assert_response :no_content
    assert_conforms_to_openapi
    api_get "/api/v1/me", token: raw_token(:mara)
    assert_response :success
    api_get "/api/v1/me", token: other.raw
    assert_api_error :unauthorized, "invalid_token"
    api_post "/api/v1/auth/login", { email: "mara@example.org", password: "new password for mara" }
    assert_response :success
  end

  test "PATCH /me/password: wrong current password is a field error, guests are forbidden" do
    api_patch "/api/v1/me/password", { current_password: "nope nope nope", new_password: "new password for mara" }, token: raw_token(:mara)
    error = assert_api_error :unprocessable_entity, "validation_failed"
    assert_equal [ "wrong" ], error.dig("details", "codes", "current_password")
    api_patch "/api/v1/me/password", { current_password: "x", new_password: "new password for guest" }, token: raw_token(:guest_new)
    assert_api_error :forbidden, "forbidden"
  end
end
