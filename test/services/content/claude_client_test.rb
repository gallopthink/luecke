require "test_helper"

class Content::ClaudeClientTest < ActiveSupport::TestCase
  Client = Content::Generators::Claude::Client
  TOOL = Content::Generators::Claude::Schema.tool

  def client(sleeps: [])
    with_claude_env { Client.new(sleeper: ->(s) { sleeps << s }) }
  end

  def call(c) = c.call(model: "claude-sonnet-5-5", system: "sys", user: "usr", tool: TOOL, max_tokens: 500)

  test "sends the key, the version, the forced tool and returns the tool input with usage" do
    stub = stub_request(:post, CLAUDE_URL)
           .with(headers: { "x-api-key" => "sk-test", "anthropic-version" => "2023-06-01", "content-type" => "application/json" }) { |req|
             body = JSON.parse(req.body)
             body["tool_choice"] == { "type" => "tool", "name" => "submit_sentences" } && body["tools"].first["name"] == "submit_sentences" && body["max_tokens"] == 500
           }.to_return(status: 200, body: tool_response("submit_sentences", { "sentences" => [] }, input_tokens: 11, output_tokens: 7))
    res = call(client)
    assert_requested stub
    assert_equal({ "sentences" => [] }, res.input)
    assert_equal({ input_tokens: 11, output_tokens: 7 }, res.usage)
    assert_equal "msg_test", res.id
  end

  test "retries 429 (honouring retry-after) and 5xx, then succeeds" do
    sleeps = []
    stub_claude({ status: 429, headers: { "retry-after" => "3" }, body: "{}" }, { status: 503, body: "{}" }, tool_response("submit_sentences", { "sentences" => [] }))
    res = call(client(sleeps: sleeps))
    assert_equal({ "sentences" => [] }, res.input)
    assert_equal [ 3.0, 2 ], sleeps
    assert_requested :post, CLAUDE_URL, times: 3
  end

  test "gives up after the configured retries with a typed error" do
    stub_claude({ status: 500, body: "{}" })
    assert_raises(Client::ServerError) { call(client) }
    assert_requested :post, CLAUDE_URL, times: 4
  end

  test "a timeout is retried and then raised as Timeout" do
    stub_request(:post, CLAUDE_URL).to_timeout
    assert_raises(Client::Timeout) { call(client) }
    assert_requested :post, CLAUDE_URL, times: 4
  end

  test "4xx is not retried; 401 is Unauthorized, 400 BadRequest" do
    stub_claude({ status: 401, body: "{}" })
    assert_raises(Client::Unauthorized) { call(client) }
    assert_requested :post, CLAUDE_URL, times: 1
    WebMock.reset!
    stub_claude({ status: 400, body: { error: { message: "bad" } }.to_json })
    error = assert_raises(Client::BadRequest) { call(client) }
    assert_match(/bad/, error.message)
  end

  test "a response without the tool call, with bad JSON or truncated is a BadResponse" do
    stub_claude({ status: 200, body: { content: [ { type: "text", text: "hi" } ], stop_reason: "end_turn" }.to_json })
    assert_raises(Client::BadResponse) { call(client) }
    WebMock.reset!
    stub_claude({ status: 200, body: "not json" })
    assert_raises(Client::BadResponse) { call(client) }
    WebMock.reset!
    stub_claude(tool_response("submit_sentences", { "sentences" => [] }, stop_reason: "max_tokens"))
    assert_raises(Client::BadResponse) { call(client) }
  end

  test "without an API key nothing is sent" do
    c = ClimateControl.modify("ANTHROPIC_API_KEY" => nil) { Client.new }
    assert_not c.available?
    assert_raises(Client::Unauthorized) { call(c) }
    assert_not_requested :post, CLAUDE_URL
  end
end
