require "test_helper"

class Content::ClaudeGeneratorTest < ActiveSupport::TestCase
  FRAME = "dat.schicken.kunden.sg.01".freeze
  RC = "ART.DAT.F.DEF".freeze

  setup { sync_rule_contexts! }

  def spec(**kw) = Content::Spec.new(rc_codes: [ RC ], cefr: "A2", domain: "arbeit_kunden", register: "neutral", frame_id: FRAME, count: 2, seed: 3, **kw)

  def item(answer: "der Kollegin", noun: "Kollegin", after: "heute das Angebot.", **over)
    { "frame_id" => FRAME, "sentence_before" => "Wir schicken", "sentence_after" => after,
      "gap" => { "type" => "np", "case" => "dat", "number" => "sg", "det" => { "type" => "def" }, "adj" => [], "noun" => noun },
      "answer" => answer, "trigger" => { "kind" => "verb", "id" => "schicken", "text_de" => "Bei „schicken“ steht die Person im Dativ." },
      "number_cue" => { "kind" => "label", "forces" => "sg" }, "lemmas" => [ "schicken", noun, "Angebot" ],
      "domain" => "arbeit_kunden", "register" => "neutral", "cefr" => "A2" }.merge(over)
  end

  def generation(*items, **usage) = tool_response("submit_sentences", { "sentences" => items }, **usage)
  def verdict(**over) = tool_response("submit_verdict", { "grammatical" => true, "natural" => true, "unambiguous" => true, "other_valid_answers" => [], "level_ok" => true, "issues" => [] }.merge(over.transform_keys(&:to_s)), input_tokens: 300, output_tokens: 60, id: "msg_v")

  def generator(budget: nil)
    with_claude_env(budget: 0.5) { Content::Generators::Claude.new(budget: budget || Content::Budget.new) }
  end

  test "the frame is the prompt skeleton: text, trigger, cue, level, banned topics and recent lemmas; the tool call is forced" do
    stub = stub_request(:post, CLAUDE_URL).with { |req|
      body = JSON.parse(req.body)
      user = body["messages"].first["content"]
      user = user.map { |b| b["text"] }.join if user.is_a?(Array)
      sys = body["system"].is_a?(Array) ? body["system"].map { |b| b["text"] }.join : body["system"].to_s
      body["tool_choice"] == { "type" => "tool", "name" => "submit_sentences" } &&
        user.include?("Wir schicken ___ heute das Angebot") && user.include?("shown as a label under the gap") && user.include?("schicken") && user.include?("level A2") && user.include?(RC) &&
        user.include?("Avoid these topics and cliches") && user.include?("Number cue") && user.include?("arbeit_kunden") &&
        sys.include?("Never write cliche textbook sentences") && sys.include?("Real life dominates") && sys.include?("concrete logical relation")
    }.to_return(status: 200, body: generation(item))
    res = generator.generate(spec)
    assert_requested stub
    assert_equal 1, res.candidates.size
  end

  test "maps the tool input to candidates with the claimed answer and the spec's metadata" do
    stub_claude(generation(item, item(noun: "Kundin", answer: "der Kundin"), input_tokens: 1200, output_tokens: 400))
    res = generator.generate(spec)
    assert_equal :claude, res.provider
    assert_equal({ input_tokens: 1200, output_tokens: 400 }, res.usage)
    assert_equal 1200 * 3 + 400 * 15, res.cost_micros
    c = res.candidates.first
    assert_equal [ "der Kollegin" ], c.claimed_answers
    assert_equal FRAME, c.frame_id
    assert_equal RC, c.claimed_primary
    assert_equal "Wir schicken", c.sentence_before
    assert_equal "claude", c.source_meta["provider"]
    assert_equal "msg_test", res.raw_ref
  end

  test "a reservation exists before the request is sent and equals the actual cost afterwards" do
    seen = nil
    stub_request(:post, CLAUDE_URL).to_return { |_req|
      seen = Content::Budget.new.spent_micros
      { status: 200, body: generation(item, input_tokens: 100, output_tokens: 50), headers: { "content-type" => "application/json" } }
    }
    generator.generate(spec)
    assert_operator seen, :>, 100 * 3 + 50 * 15, "worst-case reservation was already counted during the call"
    assert_equal 100 * 3 + 50 * 15, Content::Budget.new.spent_micros
  end

  test "an exhausted budget makes no request at all" do
    with_claude_env(budget: 0.000001) do
      gen = Content::Generators::Claude.new
      assert_raises(Content::Budget::Exhausted) { gen.generate(spec) }
    end
    assert_not_requested :post, CLAUDE_URL
    assert_equal "skipped_budget", GenerationRun.order(:id).last.status
  end

  test "a failed call keeps its reservation, one per attempt" do
    stub_claude({ status: 500, body: "{}" })
    gen = with_claude_env(budget: 0.5) { Content::Generators::Claude.new(client: Content::Generators::Claude::Client.new(sleeper: ->(_) { })) }
    assert_raises(Content::Generators::Claude::Client::ServerError) { gen.generate(spec) }
    runs = GenerationRun.where(kind: "generate").order(:id).to_a
    assert_equal 4, runs.size, "1 call + 3 retries"
    assert(runs.all? { |r| r.status == "failed" && r.cost_micros.positive? })
    assert_equal runs.sum(&:cost_micros), Content::Budget.new.spent_micros
  end

  test "the generator needs a frame and a priced model" do
    assert_raises(ArgumentError) { generator.generate(spec.with(frame_id: nil)) }
    gen = with_claude_env(prices: {}) { Content::Generators::Claude.new }
    assert_raises(Content::Budget::NoPrice) { gen.generate(spec) }
    assert_not_requested :post, CLAUDE_URL
  end

  def json(body) = { status: 200, body: body, headers: { "content-type" => "application/json" } }

  def run_topup(*responses)
    stub_request(:post, CLAUDE_URL).to_return(*responses.map { |r| json(r) })
    with_claude_env(budget: 0.5) { Content::TopUp.new.run([ spec ], provider: :claude) }.first
  end

  test "end to end: TopUp.run validates, verifies with a second call, and inserts only the correct candidates" do
    run = run_topup(generation(item, item(answer: "der Kollegen"), item(noun: "Kundin", answer: "der Kundin")), verdict)
    assert_equal "succeeded", run.status
    assert_equal 3, run.generated
    assert_equal 1, run.accepted
    assert_equal 2, run.rejected
    assert_equal 1, run.rejection_reasons["answer_mismatch"], "the engine, not the LLM, owns the answer"
    assert_equal 1, run.rejection_reasons["duplicate_text"], "the same visible text with another gap noun is refused (D-5)"
    assert_requested :post, CLAUDE_URL, times: 2 # one generation, one verification (rejected candidates before the pass cost nothing)
    ex = Exercise.status_active.where(source: "claude").sole
    assert_equal FRAME, ex.frame_id
    assert_equal [ "der Kollegin" ], ex.answers
    assert_equal false, ex.unverified
    assert_includes ex.rule_contexts.pluck(:code), RC
    assert_equal({ "generate" => 1, "verify" => 1, "topup" => 1 }, GenerationRun.group(:kind).count)
    assert_equal run.cost_micros, GenerationRun.where(kind: %w[generate verify]).sum(:cost_micros)
  end

  test "the second pass rejects a sentence the reviewer finds ambiguous; the rejection is stored, never served" do
    run = run_topup(generation(item), verdict(unambiguous: false, other_valid_answers: [ "dem Kunden" ], issues: [ "Dativ und Akkusativ" ]))
    assert_equal 0, run.accepted
    assert_equal 1, run.rejection_reasons["second_pass_rejected"]
    assert_equal "rejected", Exercise.where(source: "claude").sole.status
    assert_empty Exercise.status_active.where(source: "claude")
  end

  test "when the budget cannot cover the verifier, the candidate is rejected as unavailable, never activated, and no verify call is made" do
    stub_request(:post, CLAUDE_URL).to_return(json(generation(item, input_tokens: 1500, output_tokens: 1800)))
    runs = with_claude_env(budget: 0.040) { Content::TopUp.new.run([ spec ], provider: :claude) }
    assert_empty Exercise.status_active.where(source: "claude")
    assert_equal 1, runs.first.rejection_reasons["second_pass_unavailable"]
    assert_requested :post, CLAUDE_URL, times: 1
    assert_equal 1, GenerationRun.where(kind: "verify", status: "skipped_budget").count
    assert_operator Content::Budget.new.spent_micros, :<=, 40_000
  end

  def a_request_count = WebMock::RequestRegistry.instance.requested_signatures.hash.values.sum
end
