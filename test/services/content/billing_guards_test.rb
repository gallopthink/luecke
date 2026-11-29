require "test_helper"

# Critic blocker and majors on cost control: env names, per-attempt reservations, unbilled errors, both models priced.
class Content::BillingGuardsTest < ActiveSupport::TestCase
  Client = Content::Generators::Claude::Client
  FRAME = "dat.schicken.kunden.sg.01".freeze
  RC = "ART.DAT.F.DEF".freeze

  setup { sync_rule_contexts! }

  def spec = Content::Spec.new(rc_codes: [ RC ], cefr: "A2", domain: "arbeit_kunden", register: "neutral", frame_id: FRAME, count: 1, seed: 3)

  def ok_body(**usage) = tool_response("submit_sentences", { "sentences" => [] }, **usage)

  def gen(budget: 0.5, retries: nil)
    with_claude_env(budget: budget) do
      settings = Content::Settings.current
      settings[:claude][:retries] = retries if retries
      Content::Generators::Claude.new(client: Client.new(settings: settings, sleeper: ->(_) { }), settings: settings, budget: Content::Budget.new(settings: settings))
    end
  end

  def runs = GenerationRun.where(kind: "generate").order(:id)

  test "env names: the code reads GENERATION_DAILY_BUDGET_USD, ANTHROPIC_MODEL, ANTHROPIC_VERIFIER_MODEL, LLM_PRICES, MOCK_FALLBACK" do
    ClimateControl.modify(GENERATION_DAILY_BUDGET_USD: "0.25", ANTHROPIC_MODEL: "m-gen", ANTHROPIC_VERIFIER_MODEL: "m-ver",
                          LLM_PRICES: '{"m-gen":{"in_usd_per_mtok":1,"out_usd_per_mtok":2}}') do
      s = Content::Settings.current
      assert_equal 0.25, s.dig(:budget, :daily_usd)
      assert_equal "m-gen", s.dig(:claude, :model)
      assert_equal "m-ver", s.dig(:claude, :verifier_model)
      assert_equal({ in_usd_per_mtok: 1.0, out_usd_per_mtok: 2.0 }, s[:prices]["m-gen"])
    end
  end

  test ".env.example documents exactly the names the code reads and none of the legacy ones as live settings" do
    lines = File.readlines(Rails.root.join(".env.example")).reject { |l| l.start_with?("#") }
    live = lines.filter_map { |l| l[/\A([A-Z_]+)=/, 1] }
    %w[ANTHROPIC_API_KEY GENERATION_DAILY_BUDGET_USD ANTHROPIC_MODEL ANTHROPIC_VERIFIER_MODEL LLM_PRICES MOCK_FALLBACK].each { |n| assert_includes live, n }
    assert_empty live & Content::Settings::LEGACY_ENV.keys
    price = lines.detect { |l| l.start_with?("LLM_PRICES=") }.split("=", 2).last
    assert_equal({ "in_usd_per_mtok" => 3.0, "out_usd_per_mtok" => 15.0 }, JSON.parse(price)["claude-sonnet-5-5"])
  end

  test "legacy variable names produce one warning each; the new names produce none" do
    warnings = Content::Settings.legacy_env_warnings("LLM_DAILY_BUDGET_USD" => "1", "LLM_GENERATOR_MODEL" => "x", "LLM_VERIFIER_MODEL" => "", "FEEDBACK_LLM_POLISH" => "1")
    assert_equal 3, warnings.size
    assert_match(/LLM_DAILY_BUDGET_USD.*GENERATION_DAILY_BUDGET_USD/, warnings[0])
    assert_match(/LLM_GENERATOR_MODEL.*ANTHROPIC_MODEL/, warnings[1])
    assert_match(/FEEDBACK_LLM_POLISH/, warnings[2])
    assert_empty Content::Settings.legacy_env_warnings("GENERATION_DAILY_BUDGET_USD" => "1", "ANTHROPIC_MODEL" => "x")
  end

  test "mock fallback: on in development and test, off in the production block, MOCK_FALLBACK overrides" do
    yml = YAML.safe_load_file(Rails.root.join("config/content.yml"), aliases: true)
    assert_equal true, yml.dig("development", "mock_fallback")
    assert_equal true, yml.dig("test", "mock_fallback")
    assert_equal false, yml.dig("production", "mock_fallback")
    ClimateControl.modify(MOCK_FALLBACK: "false") { assert_equal false, Content::Settings.current[:mock_fallback] }
    ClimateControl.modify(MOCK_FALLBACK: "true") { assert_equal true, Content::Settings.current[:mock_fallback] }
    ClimateControl.modify(MOCK_FALLBACK: nil, CONTENT_MOCK_FALLBACK: "0") { assert_equal false, Content::Settings.current[:mock_fallback] }
  end

  test "provider needs BOTH the generator and the verifier model priced" do
    prices = ContentSupport::PRICES
    with_claude_env(budget: 0.5, prices: prices, model: "claude-sonnet-5-5") do
      ClimateControl.modify(ANTHROPIC_VERIFIER_MODEL: "claude-haiku-x") { assert_equal :mock, Content::TopUp.new.provider }
      ClimateControl.modify(ANTHROPIC_VERIFIER_MODEL: "claude-haiku-x", LLM_PRICES: JSON.generate(prices.merge("claude-haiku-x" => prices.values.first))) do
        assert_equal :claude, Content::TopUp.new.provider
      end
      assert_equal :claude, Content::TopUp.new.provider
    end
    ClimateControl.modify(MOCK_FALLBACK: "false") { with_claude_env(budget: 0.5, prices: {}) { assert_nil Content::TopUp.new.provider } }
  end

  test "no key: nothing is reserved and nothing is sent" do
    g = with_claude_env(key: nil, budget: 0.5) { Content::Generators::Claude.new }
    ClimateControl.modify(ANTHROPIC_API_KEY: nil) { assert_raises(Client::Unauthorized) { g.generate(spec) } }
    assert_equal 0, GenerationRun.count
    assert_not_requested :post, CLAUDE_URL
  end

  test "each HTTP attempt reserves on its own: a retry after a 5xx adds a second reservation, the success settles only its own" do
    stub_claude({ status: 503, body: "{}" }, ok_body(input_tokens: 100, output_tokens: 10))
    res = gen.generate(spec.with(count: 1)) rescue nil
    assert_equal 2, runs.size
    failed, ok = runs.to_a
    assert_equal "failed", failed.status
    assert_operator failed.cost_micros, :>, 1000
    assert_equal "succeeded", ok.status
    assert_equal 100 * 3 + 10 * 15, ok.cost_micros
    assert_equal failed.cost_micros + ok.cost_micros, Content::Budget.new.spent_micros
    assert_equal ok.cost_micros, res.cost_micros if res
  end

  test "retries stop when the next attempt no longer fits in the cap: billed estimates never exceed it" do
    stub_claude({ status: 500, body: "{}" })
    est = 37_443
    cap = (est * 2.5 / 1_000_000)
    assert_raises(Content::Budget::Exhausted) { gen(budget: cap).generate(spec) }
    assert_requested :post, CLAUDE_URL, times: 2
    assert_operator Content::Budget.new.spent_micros, :<=, (cap * 1_000_000).round
  end

  test "401, 403 and 400 are not billed: the reservation is released and nothing is retried" do
    [ 401, 403, 400 ].each do |code|
      GenerationRun.delete_all
      WebMock.reset!
      stub_claude({ status: code, body: "{}" })
      assert_raises(Client::ApiError) { gen.generate(spec) }
      assert_requested :post, CLAUDE_URL, times: 1
      assert_equal 0, Content::Budget.new.spent_micros, "status #{code}"
      assert_equal "failed", runs.last.status
    end
  end

  test "429 is not billed either but is retried; 529 and timeouts keep the reservation" do
    stub_claude({ status: 429, body: "{}" }, ok_body(input_tokens: 10, output_tokens: 10))
    gen.generate(spec)
    assert_equal 0, runs.first.cost_micros
    assert_equal 10 * 3 + 10 * 15, Content::Budget.new.spent_micros

    GenerationRun.delete_all
    WebMock.reset!
    stub_claude({ status: 529, body: "{}" })
    assert_raises(Client::ServerError) { gen.generate(spec) }
    assert_equal 4, runs.size
    assert(runs.all? { |r| r.cost_micros.positive? })

    GenerationRun.delete_all
    WebMock.reset!
    stub_request(:post, CLAUDE_URL).to_timeout
    assert_raises(Client::Timeout) { gen(retries: 0).generate(spec) }
    assert_operator Content::Budget.new.spent_micros, :>, 0
  end

  test "the verifier follows the same rules: no key means no reservation, 401 is released" do
    cand = Content::SeedLoader.candidate_for(registry.seeds.all.first)
    v = with_claude_env(key: nil, budget: 0.5) { Content::Generators::Claude::Verifier.new }
    ClimateControl.modify(ANTHROPIC_API_KEY: nil) { assert_raises(Client::Unauthorized) { v.call(cand, { answers: [ "x" ] }) } }
    assert_equal 0, GenerationRun.count
    stub_claude({ status: 401, body: "{}" })
    v2 = with_claude_env(budget: 0.5) { Content::Generators::Claude::Verifier.new(client: Client.new(sleeper: ->(_) { })) }
    assert_raises(Client::Unauthorized) { v2.call(cand, { answers: [ "x" ] }) }
    assert_equal 0, Content::Budget.new.spent_micros
  end

  test "the polish kind is gone" do
    assert_not_includes GenerationRun.kinds.keys, "polish"
    assert_not_includes Content::Budget::PAID_KINDS, "polish"
    assert_nil Content::Settings.current[:feedback]
  end
end
