require "yaml"

module Learning
  # Immutable view on config/learning.yml. Pure: no Rails. `Params.default` carries the shipped values so lib code
  # and the simulation run without Rails; `Params.from_hash` deep-merges overrides (tests, tuning experiments).
  #
  #   params.gamma            # => 0.92
  #   params.stability.max    # => 180
  #   params[:lambda]         # => 0.6   (`lambda` is a Kernel method, so use [] for it)
  class Params
    DEFAULTS = {
      gamma: 0.92, k_prior: 2, lambda: 0.6, theta: 0.85,
      stability: { initial: 1.0, correct_x: 2.0, wrong_x: 0.5, min: 0.5, max: 180, streak_after: 3, streak_x: 3.5 },
      cold: { minutes: 10, weight: 0.4 },
      thresholds: { weak: 0.35, mid: 0.55, mastered: 0.75, prereq: 0.6 },
      prior: { at_or_below_level: 0.6, above_level: 0.4, backoff_min_evidence: 3.0, sibling_k: 2.0, tier_prior: 0.6, neutral: 0.5 },
      tier: { window: 5, up_accuracy: 0.8, min_since_change: 2, down_misses: 3, max: 5 },
      plan: { drill: 6, frontier: 3, review: 1 },
      trigger: { slots: 0, focus_size: 3, learn_attempts: 4, learn_streak: 3, give_up_attempts: 12, refresh_days: 14, sticky_days: 2, min_pool: 4, spacing_window: 3 },
      burst: { repeats: 0, min_gap: 3, window_minutes: 45 },
      placement_target: 20,
      session: { size: 10, resume_days: 7, max_review: 2 },
      challenge: { enabled: true, target: 0.85, window: 20, min_history: 10, step: 0.05, hard_base: 2, hard_min: 1, hard_max: 6, hard_below: 0.6 },
      selector: { guarantee_numerator: 5, guarantee_denominator: 6, contrast_after: 0, focus_size: 3, drill_weights: [ 0.7, 0.2, 0.1 ],
                  top_k: 5, work_share_target: 0.3, level_cap: 1, frontier_max_attempts: 3, overdue_cap: 3.0,
                  history_limit: 300, improved_delta: 0.05 },
      placement: { cover_min: 0.25, hold_margin: 0.35, ramp_streak: 2, down_window: 3, down_misses: 2, min_attempts: 3, pass: 0.65, lower_pass: 0.6, weight_cap: 3 },
      variety: { no_repeat_window: 50, frame_window: 15, lemma_window: 10, session_lemma_window: 5, recent_floor: 10, replenish: false },
      low_water: 20,
      points: { eszett_bonus: 1 },
      leaderboards: { top_n: 50, cache_ttl_seconds: 30, hide_locked_names: false },
      groups: { invite_ttl_days: 30 }
    }.freeze

    class << self
      def default = @default ||= new(DEFAULTS)

      def from_hash(overrides = {}) = new(deep_merge(DEFAULTS, symbolize(overrides || {})))

      # `env` selects the top-level block of a YAML file shaped like config/learning.yml.
      def load_file(path, env: "test")
        raw = YAML.safe_load_file(path, aliases: true, symbolize_names: true) || {}
        from_hash(raw.fetch(env.to_sym, raw))
      end

      def deep_merge(base, over)
        base.merge(over) { |_k, a, b| a.is_a?(Hash) && b.is_a?(Hash) ? deep_merge(a, b) : b }
      end

      def symbolize(value)
        case value
        when Hash then value.to_h { |k, v| [ k.to_sym, symbolize(v) ] }
        when Array then value.map { |v| symbolize(v) }
        else value
        end
      end
    end

    def initialize(hash)
      @hash = hash.freeze
    end

    def to_h = @hash

    def [](key)
      value = @hash.fetch(key.to_sym) { raise KeyError, "unknown learning parameter #{key.inspect}" }
      value.is_a?(Hash) ? Params.new(value) : value
    end

    def with(overrides) = Params.from_hash(Params.deep_merge(@hash, Params.symbolize(overrides)))

    def method_missing(name, *args)
      return super unless args.empty? && @hash.key?(name)

      self[name]
    end

    def respond_to_missing?(name, include_private = false) = @hash.key?(name) || super
  end
end
