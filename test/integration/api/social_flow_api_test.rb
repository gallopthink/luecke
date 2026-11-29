require "test_helper"

# Leaderboards, groups, display names and name reports through /api/v1.
class SocialFlowApiTest < ActionDispatch::IntegrationTest
  def mara = raw_token(:mara)
  def tom = raw_token(:tom)
  def guest = raw_token(:guest_progress)
  def admin = raw_token(:admin)

  test "global leaderboard: weekly and all-time, ranks are competition ranks, me is present for a named user" do
    %w[week all].each do |period|
      api_get "/api/v1/leaderboards?period=#{period}", token: mara
      assert_response :success
      assert_conforms_to_openapi
      board = json_body
      assert board["me"], "mara has a name and points"
      ranks = board["entries"].map { |e| e["rank"] }
      assert_equal ranks.sort, ranks
    end
  end

  test "a user without a display name sees the board but is not on it" do
    api_get "/api/v1/leaderboards", token: tom
    assert_response :success
    assert_conforms_to_openapi
    assert_nil json_body["me"]
    assert json_body["needs_display_name"]
  end

  test "topic scope, validation and group scope (404 for non-members)" do
    sync_rule_contexts!
    api_get "/api/v1/topics", token: mara
    topic = (json_body["topics"] || json_body["items"]).first["id"]
    api_get "/api/v1/leaderboards?scope=topic&topic=#{topic}", token: mara
    assert_response :success
    assert_conforms_to_openapi
    api_get "/api/v1/leaderboards?scope=topic", token: mara
    assert_api_error 422, "validation_failed"
    api_get "/api/v1/leaderboards?scope=nonsense", token: mara
    assert_api_error 422, "validation_failed"
    api_get "/api/v1/leaderboards?scope=group&group_id=grp_KURSB1000000001", token: mara
    assert_response :success
    assert_conforms_to_openapi
    api_get "/api/v1/leaderboards?scope=group&group_id=grp_KURSB1000000001", token: tom
    assert_api_error 404, "not_found"
    api_get "/api/v1/leaderboards", token: nil
    assert_api_error 401, "unauthenticated"
  end

  test "group lifecycle: name required, create, preview, join, leave, kick, owner-only" do
    api_post "/api/v1/groups", { name: "Meine Gruppe" }, token: tom
    assert_api_error 403, "display_name_required"

    api_patch "/api/v1/me", { display_name: "Tomate" }, token: tom
    assert_response :success
    assert_conforms_to_openapi
    api_post "/api/v1/groups", { name: "Tomatenbande" }, token: tom
    assert_response :created
    assert_conforms_to_openapi
    group = json_body["group"]
    code = group["invite_code"]
    assert_match(/\A[0-9A-HJKMNP-TV-Z]{4}-[0-9A-HJKMNP-TV-Z]{4}\z/, code)
    assert_equal "owner", group["role"]

    # a fresh guest with a name previews and joins
    api_post "/api/v1/auth/guest"
    visitor = json_body["token"]
    api_get "/api/v1/groups/preview?code=#{code}", token: visitor
    assert_response :success
    assert_conforms_to_openapi
    api_post "/api/v1/groups/join", { invite_code: code }, token: visitor
    assert_api_error 403, "display_name_required"
    api_patch "/api/v1/me", { display_name: "Besucher" }, token: visitor
    assert_response :success
    api_post "/api/v1/groups/join", { invite_code: "ZZZZZZZZ" }, token: visitor
    assert_api_error 404, "invalid_invite_code"
    api_post "/api/v1/groups/join", { invite_code: code }, token: visitor
    assert_response :success
    assert_conforms_to_openapi
    api_post "/api/v1/groups/join", { invite_code: code.downcase }, token: visitor
    assert_response :success, "joining twice is harmless"
    # D-16: both parameter names work on both endpoints
    api_get "/api/v1/groups/preview?invite_code=#{code}", token: visitor
    assert_response :success
    api_post "/api/v1/groups/join", { code: code }, token: visitor
    assert_response :success
    api_post "/api/v1/groups/join", { code: "ZZZZZZZZ" }, token: visitor
    assert_api_error 404, "invalid_invite_code"

    api_get "/api/v1/groups", token: visitor
    assert_response :success
    assert_conforms_to_openapi
    assert_equal 1, json_body["groups"].size
    group_id = group["id"]
    api_get "/api/v1/groups/#{group_id}", token: visitor
    assert_response :success
    assert_conforms_to_openapi
    visitor_id = User.find_by!(display_name: "Besucher").public_id

    # a plain member may not kick; the owner may
    api_delete "/api/v1/groups/#{group_id}/members/#{visitor_id}", token: visitor
    assert_api_error 403, "forbidden"
    api_delete "/api/v1/groups/#{group_id}/members/#{visitor_id}", token: tom
    assert_response :no_content
    api_get "/api/v1/groups/#{group_id}", token: visitor
    assert_api_error 404, "not_found"

    # leaving as a member
    api_post "/api/v1/groups/join", { invite_code: code }, token: visitor
    api_delete "/api/v1/groups/#{group_id}/membership", token: visitor
    assert_response :no_content
    api_get "/api/v1/groups/#{group_id}", token: visitor
    assert_api_error 404, "not_found"
  end

  test "display names: blocklist, uniqueness, report and admin rename/lock" do
    api_patch "/api/v1/me", { display_name: "Mara" }, token: tom
    assert_api_error 422, "validation_failed"
    blocked = File.readlines(Rails.root.join("data/grammar/blocklist_de.txt"), chomp: true).reject { |l| l.blank? || l.start_with?("#") }.first
    api_patch "/api/v1/me", { display_name: blocked }, token: tom
    assert_response :unprocessable_entity

    api_patch "/api/v1/me", { display_name: "Tomate" }, token: tom
    assert_response :success
    tom_id = User.find_by!(display_name: "Tomate").public_id

    api_post "/api/v1/users/#{tom_id}/report", { category: "inappropriate" }, token: mara
    assert_response :success
    assert_conforms_to_openapi
    api_post "/api/v1/users/#{tom_id}/report", { category: "inappropriate" }, token: mara
    assert_response :success, "a repeat merges"
    api_post "/api/v1/users/#{User.find_by!(display_name: 'Mara').public_id}/report", { category: "inappropriate" }, token: mara
    assert_api_error 422, "validation_failed"

    api_get "/api/v1/admin/reports?kind=name", token: admin
    assert_response :success
    assert_conforms_to_openapi
    assert_equal 1, json_body["entries"].size

    api_patch "/api/v1/admin/users/#{tom_id}", { display_name: "Spieler 42", name_locked: true }, token: admin
    assert_response :success
    assert_equal "Spieler 42", User.find_by!(public_id: tom_id).display_name
    api_patch "/api/v1/me", { display_name: "Wieder Tomate" }, token: tom
    assert_response :forbidden, "a locked name cannot be changed by the user"
    api_get "/api/v1/admin/reports?kind=name", token: admin
    assert_empty json_body["entries"]
  end
end
