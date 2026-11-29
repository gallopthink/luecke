# Conveniences for /api/v1 integration tests.
module ApiHelper
  JSON_HEADERS = { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json" }.freeze

  def bearer(raw) = { "Authorization" => "Bearer #{raw}" }

  def api_headers(token = nil, extra = {})
    headers = JSON_HEADERS.dup
    headers.merge!(bearer(token)) if token
    headers.merge(extra)
  end

  def api_post(path, params = nil, token: nil, headers: {})
    post path, params: params&.to_json, headers: api_headers(token, headers)
  end

  def api_patch(path, params = nil, token: nil, headers: {})
    patch path, params: params&.to_json, headers: api_headers(token, headers)
  end

  def api_delete(path, params = nil, token: nil, headers: {})
    delete path, params: params&.to_json, headers: api_headers(token, headers)
  end

  def api_get(path, token: nil, headers: {})
    get path, headers: api_headers(token, headers)
  end

  def json_body = JSON.parse(response.body)

  # Asserts the error envelope (docs/api-contract.md 0.1) and returns it.
  def assert_api_error(status, code)
    assert_response status
    assert_equal "application/json", response.media_type
    error = json_body.fetch("error")
    assert_equal code, error["code"]
    assert error["message"].present?, "German message expected"
    assert_equal response.headers["X-Request-Id"], error["request_id"], "request id must match the header"
    assert_conforms_to_openapi if OpenapiHelper.path_template(request.path)
    error
  end
end
