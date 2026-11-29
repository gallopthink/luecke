module Content
  # Content pipeline settings: config/content.yml with the environment overrides of docs/02-architecture.md 9.6.
  # Read on every call (cheap) so tests can use ClimateControl.
  module Settings
    module_function

    def current
      base = deep_dup(Rails.configuration.x.content.to_h)
      env = ENV
      base[:jaccard] = Float(env["SIMILARITY_JACCARD"]) if env["SIMILARITY_JACCARD"].present?
      base[:low_water] = Integer(env["TOPUP_LOW_WATER"]) if env["TOPUP_LOW_WATER"].present?
      base[:batch_size] = Integer(env["TOPUP_BATCH_SIZE"]) if env["TOPUP_BATCH_SIZE"].present?
      base[:topup_enabled] = env["TOPUP_ENABLED"] != "0" if env["TOPUP_ENABLED"].present?
      mock = env["MOCK_FALLBACK"].presence || env["CONTENT_MOCK_FALLBACK"].presence
      base[:mock_fallback] = %w[1 true yes on].include?(mock.to_s.downcase) if mock
      base[:budget][:daily_usd] = Float(env["GENERATION_DAILY_BUDGET_USD"]) if env["GENERATION_DAILY_BUDGET_USD"].present?
      base[:claude][:model] = env["ANTHROPIC_MODEL"] if env["ANTHROPIC_MODEL"].present?
      base[:claude][:verifier_model] = env["ANTHROPIC_VERIFIER_MODEL"].presence || base[:claude][:model]
      base[:prices] = parse_prices(env["LLM_PRICES"])
      base
    end

    # Names that earlier drafts of .env.example used; the code never read them, so a deployment that set them silently ran with the defaults.
    LEGACY_ENV = { "LLM_DAILY_BUDGET_USD" => "GENERATION_DAILY_BUDGET_USD", "LLM_GENERATOR_MODEL" => "ANTHROPIC_MODEL",
                   "LLM_VERIFIER_MODEL" => "ANTHROPIC_VERIFIER_MODEL", "FEEDBACK_LLM_POLISH" => nil }.freeze

    # One warning per legacy variable that is set (boot-time check, config/initializers/content_env.rb).
    def legacy_env_warnings(env = ENV)
      LEGACY_ENV.filter_map do |old, new|
        next if env[old].blank?

        new ? "#{old} is set but ignored: the code reads #{new}" : "#{old} is set but ignored: LLM polish of feedback notes was removed"
      end
    end

    # {"model" => {in_usd_per_mtok:, out_usd_per_mtok:}}. A model without an entry is never called.
    def parse_prices(json)
      return {} if json.blank?

      JSON.parse(json).each_with_object({}) do |(model, p), out|
        out[model.to_s] = { in_usd_per_mtok: Float(p["in_usd_per_mtok"]), out_usd_per_mtok: Float(p["out_usd_per_mtok"]) }
      end
    rescue JSON::ParserError, ArgumentError, TypeError
      {}
    end

    def api_key = ENV["ANTHROPIC_API_KEY"].presence

    def deep_dup(obj)
      case obj
      when Hash then obj.each_with_object({}) { |(k, v), h| h[k] = deep_dup(v) }
      when Array then obj.map { |v| deep_dup(v) }
      else obj
      end
    end
  end
end
