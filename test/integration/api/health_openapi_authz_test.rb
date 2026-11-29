require "test_helper"

class HealthApiTest < ActionDispatch::IntegrationTest
  test "GET /health is public and conforms" do
    api_get "/api/v1/health"
    assert_response :success
    body = assert_conforms_to_openapi
    assert_equal "ok", body["checks"]["database"]
    assert_equal "ok", body["checks"]["pool"], "fixtures contain active exercises"
    assert_includes %w[ok degraded], body["status"]
    assert body["version"].present?
  end

  test "an empty pool or a missing queue only degrades (still 200)" do
    Exercise.update_all(status: "retired")
    api_get "/api/v1/health"
    assert_response :success
    assert_equal "empty", json_body["checks"]["pool"]
    assert_equal "degraded", json_body["status"]
  end

  test "a dead database is 503 down" do
    Health.stub :database_check, "down" do
      api_get "/api/v1/health"
    end
    assert_response :service_unavailable
    assert_equal "down", json_body["status"]
    assert_conforms_to_openapi
  end

  test "queue check is disabled when no supervisor is expected" do
    ClimateControl.modify(SOLID_QUEUE_IN_PUMA: nil) do
      assert_equal "disabled", Health.queue_check(Time.current)
    end
  end

  test "queue check reports ok only with a fresh heartbeat" do
    ClimateControl.modify(SOLID_QUEUE_IN_PUMA: "1") do
      assert_equal "down", Health.queue_check(Time.current)
      SolidQueue::Process.create!(kind: "Supervisor", last_heartbeat_at: Time.current, pid: 1, name: "test-supervisor")
      assert_equal "ok", Health.queue_check(Time.current)
      assert_equal "down", Health.queue_check(10.minutes.from_now)
    end
  end

  test "Rails liveness probe /up is plain 200" do
    get "/up"
    assert_response :success
  end
end

class OpenapiServingTest < ActionDispatch::IntegrationTest
  test "GET /openapi.yaml serves the contract file" do
    get "/api/v1/openapi.yaml"
    assert_response :success
    assert_equal "application/yaml", response.media_type
    assert_equal File.binread(Rails.root.join("docs/openapi.yaml")), response.body.b
    assert_match(/public/, response.headers["Cache-Control"])
  end
end

class AdminAuthorizationTest < ActionDispatch::IntegrationTest
  ADMIN_ENDPOINTS = [
    [ :get, "/api/v1/admin/reports" ],
    [ :get, "/api/v1/admin/exercises/ex_X1234567890ABCDE" ],
    [ :post, "/api/v1/admin/exercises/ex_X1234567890ABCDE/approve" ],
    [ :post, "/api/v1/admin/exercises/ex_X1234567890ABCDE/reject" ],
    [ :post, "/api/v1/admin/topup" ],
    [ :get, "/api/v1/admin/pool" ],
    [ :get, "/api/v1/admin/generation_runs" ],
    [ :patch, "/api/v1/admin/users/usr_X1234567890ABCDE" ],
    [ :get, "/api/v1/admin/rule_cards" ]
  ].freeze

  def call(verb, path, token)
    send(verb, path, params: (verb == :get ? nil : "{}"), headers: api_headers(token))
  end

  test "every admin endpoint is 401 without credentials" do
    ADMIN_ENDPOINTS.each do |verb, path|
      call(verb, path, nil)
      assert_response :unauthorized, "#{verb} #{path}"
    end
  end

  test "every admin endpoint is 403 for guests and normal registered users" do
    ADMIN_ENDPOINTS.each do |verb, path|
      %i[guest_new mara].each do |who|
        call(verb, path, raw_token(who))
        assert_api_error :forbidden, "forbidden"
      end
    end
  end

  test "admins pass authorization: no 401/403, only the endpoint's own answers" do
    ADMIN_ENDPOINTS.each do |verb, path|
      call(verb, path, raw_token(:admin))
      refute_includes [ 401, 403, 501 ], response.status, "#{verb} #{path} answered #{response.status}"
      assert_conforms_to_openapi
    end
  end
end

class AuthenticatedEndpointsTest < ActionDispatch::IntegrationTest
  PROTECTED = [
    [ :post, "/api/v1/sessions" ], [ :get, "/api/v1/sessions/current" ], [ :get, "/api/v1/sessions/ses_ABCDEFGHIJKL" ],
    [ :post, "/api/v1/sessions/ses_ABCDEFGHIJKL/next_item" ], [ :get, "/api/v1/sessions/ses_ABCDEFGHIJKL/recap" ],
    [ :post, "/api/v1/items/itm_ABCDEFGHIJKL/answer" ], [ :post, "/api/v1/items/itm_ABCDEFGHIJKL/report" ],
    [ :get, "/api/v1/me/progress" ], [ :get, "/api/v1/me/mastery" ], [ :get, "/api/v1/leaderboards" ],
    [ :get, "/api/v1/groups" ], [ :get, "/api/v1/groups/preview" ], [ :get, "/api/v1/groups/grp_ABCDEFGHIJKL" ],
    [ :delete, "/api/v1/groups/grp_ABCDEFGHIJKL/membership" ], [ :delete, "/api/v1/groups/grp_ABCDEFGHIJKL/members/usr_ABCDEFGHIJKL" ],
    [ :post, "/api/v1/groups/grp_ABCDEFGHIJKL/invite/rotate" ], [ :post, "/api/v1/users/usr_ABCDEFGHIJKL/report" ]
  ].freeze
  PUBLIC = [ [ :get, "/api/v1/topics" ], [ :get, "/api/v1/rule_cards" ], [ :get, "/api/v1/rule_cards/ART.DAT" ] ].freeze

  def call(verb, path, token = nil)
    send(verb, path, params: (verb == :get ? nil : "{}"), headers: api_headers(token))
  end

  test "every user endpoint answers 401 anonymously and never 501" do
    PROTECTED.each do |verb, path|
      call(verb, path)
      assert_response :unauthorized, "#{verb} #{path} anonymous"
      call(verb, path, raw_token(:mara))
      refute_equal 501, response.status, "#{verb} #{path} must be implemented"
      assert_conforms_to_openapi
    end
  end

  test "public content endpoints need no credentials" do
    PUBLIC.each do |verb, path|
      call(verb, path)
      assert_response :success, path
      assert_conforms_to_openapi
    end
  end

  test "creating or joining a group needs a display name (403 display_name_required)" do
    call(:post, "/api/v1/groups", raw_token(:tom))
    assert_api_error :forbidden, "display_name_required"
    call(:post, "/api/v1/groups/join", raw_token(:tom))
    assert_api_error :forbidden, "display_name_required"
    api_post "/api/v1/groups", { name: "Kurs B1" }, token: raw_token(:mara)
    assert_response :created
  end
end
