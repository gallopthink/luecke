require "test_helper"

# The contract validator must actually bite: a response that violates the schema is rejected.
class OpenapiHelperTest < ActionDispatch::IntegrationTest
  FakeRequest = Struct.new(:path, :request_method)
  FakeResponse = Struct.new(:status, :media_type, :body)

  def check(path, verb, status, body)
    assert_conforms_to_openapi(request: FakeRequest.new(path, verb), response: FakeResponse.new(status, "application/json", body.to_json))
  end

  test "accepts a conforming body" do
    ok = { "status" => "ok", "version" => "1", "checks" => { "database" => "ok", "queue" => "ok", "pool" => "ok" } }
    assert_equal ok, check("/api/v1/health", "GET", 200, ok)
  end

  test "rejects a body that misses a required field" do
    assert_raises(Minitest::Assertion) { check("/api/v1/health", "GET", 200, { "status" => "ok" }) }
  end

  test "rejects an enum violation" do
    bad = { "status" => "great", "version" => "1", "checks" => { "database" => "ok", "queue" => "ok", "pool" => "ok" } }
    assert_raises(Minitest::Assertion) { check("/api/v1/health", "GET", 200, bad) }
  end

  test "rejects an undocumented status and an unknown path" do
    assert_raises(Minitest::Assertion) { check("/api/v1/health", "GET", 418, {}) }
    assert_raises(Minitest::Assertion) { check("/api/v1/nope", "GET", 200, {}) }
  end

  test "path templates prefer literal segments over parameters" do
    assert_equal "/groups/join", OpenapiHelper.path_template("/api/v1/groups/join")
    assert_equal "/groups/{group_id}", OpenapiHelper.path_template("/api/v1/groups/grp_ABCDEFGHIJKL")
    assert_equal "/sessions/current", OpenapiHelper.path_template("/api/v1/sessions/current")
    assert_equal "/sessions/{session_id}/recap", OpenapiHelper.path_template("/api/v1/sessions/ses_X/recap")
  end

  test "error envelopes validate against the Error schema" do
    envelope = { "error" => { "code" => "x", "message" => "y" } }
    check("/api/v1/health", "GET", 500, envelope)
    assert_raises(Minitest::Assertion) { check("/api/v1/health", "GET", 500, { "oops" => true }) }
  end
end
