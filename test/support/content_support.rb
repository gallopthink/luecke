# Helpers for the content pipeline tests: rule-context sync, candidates from seeds, Claude API stubs.
module ContentSupport
  CLAUDE_URL = "https://api.anthropic.com/v1/messages".freeze
  PRICES = { "claude-sonnet-5-5" => { "in_usd_per_mtok" => 3.0, "out_usd_per_mtok" => 15.0 } }.freeze

  def registry = Grammar::Registry.current

  def sync_rule_contexts! = Content::RuleContextSync.call

  def seed(id) = registry.seeds.find(id)

  SEED_SUBSET_DIR = Dir.mktmpdir("seed-subset")
  Minitest.after_run { FileUtils.rm_rf(SEED_SUBSET_DIR) }

  # Syncs the rule-contexts and imports the first `take` seeds plus `extra` ids (fast: the whole bank takes seconds per test).
  def load_seed_subset!(take: 40, extra: [])
    sync_rule_contexts!
    path = File.join(SEED_SUBSET_DIR, "seeds-#{take}-#{extra.join('_')}.yaml")
    unless File.exist?(path)
      raw = YAML.safe_load_file(File.join(Grammar::Data.dir, "seed_sentences.yaml"), aliases: true)
      raw["sentences"] = raw["sentences"].select.with_index { |h, i| i < take || extra.include?(h["id"]) }
      # extra ids may also come from the word-order and preposition seeds (their own files)
      %w[order_seeds prep_seeds].each do |f|
        file = File.join(Grammar::Data.dir, "#{f}.yaml")
        raw["sentences"] += YAML.safe_load_file(file, aliases: true)["sentences"].select { |h| extra.include?(h["id"]) } if File.exist?(file)
      end
      File.write(path, raw.to_yaml)
    end
    Content::SeedLoader.load!(path)
  end

  def candidate_from_seed(id, **overrides)
    c = Content::SeedLoader.candidate_for(seed(id))
    overrides.each { |k, v| c[k] = v }
    c
  end

  def ctx(source: :mock, spec: nil, view: nil, verifier: nil, **settings)
    base = Content::Settings.current.merge(settings)
    Content::Validators::Context.new(registry: registry, source: source, spec: spec, view: view, verifier: verifier, settings: base)
  end

  def run_pipeline(candidate, **opts) = Content::Validators::Pipeline.run(candidate, ctx(**opts))

  def with_claude_env(budget: nil, key: "sk-test", prices: PRICES, model: nil, &block)
    env = { "ANTHROPIC_API_KEY" => key, "LLM_PRICES" => JSON.generate(prices), "GENERATION_DAILY_BUDGET_USD" => budget&.to_s,
            "ANTHROPIC_MODEL" => model, "ANTHROPIC_VERIFIER_MODEL" => nil }
    ClimateControl.modify(env, &block)
  end

  def tool_response(name, input, input_tokens: 1000, output_tokens: 500, id: "msg_test", stop_reason: "tool_use")
    {
      id: id, type: "message", role: "assistant", model: "claude-sonnet-5-5", stop_reason: stop_reason,
      content: [ { type: "tool_use", id: "toolu_1", name: name, input: input } ], usage: { input_tokens: input_tokens, output_tokens: output_tokens }
    }.to_json
  end

  def stub_claude(*responses)
    stub = stub_request(:post, CLAUDE_URL)
    stub.to_return(*responses.map { |r| r.is_a?(Hash) ? r : { status: 200, body: r, headers: { "content-type" => "application/json" } } })
  end
end

class ActiveSupport::TestCase
  include ContentSupport
end
