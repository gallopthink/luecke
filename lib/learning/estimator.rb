
module Learning
  # Mastery estimates with hierarchical back-off (docs/02-architecture.md 6.2): a sparse rule-context borrows strength
  # from the other rule-contexts of the same parent. Immutable snapshot of one learner's states; memoises per RC.
  #
  #   prior(rc)     = pooled sibling mean (shrunk towards the level prior) when siblings carry >= 3 pseudo-observations,
  #                   else the level prior: 0.6 at or below the level estimate, 0.4 above it
  #   p_hat(rc)     = (succ + k*prior) / (succ + fail + k)
  #   effective(rc) = p_hat * (lambda + (1-lambda) * R)
  class Estimator
    attr_reader :catalog, :states, :level, :params

    # states: {rc_code => Mastery::State}; level: "A1".."C1" or nil (unknown = A1).
    # neutral_prior: when set, every RC gets this level prior regardless of the level estimate (the level estimate itself
    # must not depend on a prior derived from the level estimate).
    def initialize(catalog:, states:, level: nil, params: Params.default, neutral_prior: nil)
      @catalog = catalog
      @states = states
      @level = level || "A1"
      @params = params
      @neutral_prior = neutral_prior
      @prior_cache = {}
      @group_sums = nil
    end

    def state(code) = @states[code]

    def level_index = Catalog.level_index(@level) || 0

    def level_prior(code)
      return @neutral_prior if @neutral_prior

      info = @catalog[code]
      above = info && info.cefr_index > level_index
      above ? @params.prior.above_level : @params.prior.at_or_below_level
    end

    def prior(code)
      @prior_cache[code] ||= compute_prior(code)
    end

    def p_hat(code) = Mastery.p_hat(@states[code], prior: prior(code), params: @params)

    def effective(code, at) = Mastery.effective(@states[code], prior: prior(code), at: at, params: @params)

    def classify(code, at)
      return :new unless @states.key?(code)

      Mastery.classify(effective(code, at), @params)
    end

    def due?(code, at) = Scheduler.due?(@states[code], at, @params)

    # Placement/level estimate from everything practised so far (PlacementMath.estimate over per-RC rows). It uses p_hat,
    # not the retention-decayed value: the level measures what was learned, forgetting only affects due dates and drilling.
    def level_estimate(at, attempts:, coverage: false, hold: nil)
      return neutral.level_estimate(at, attempts: attempts, coverage: coverage, hold: hold) unless @neutral_prior

      rows = @states.filter_map do |code, st|
        info = @catalog[code] or next
        { cefr: info.cefr, n: st.n, eff: p_hat(code) }
      end
      PlacementMath.estimate(rows, attempts: attempts, params: @params, totals: (coverage ? level_totals : nil), hold_index: hold && Catalog.level_index(hold))
    end

    # Number of rule-contexts per CEFR level in the catalog.
    def level_totals
      @level_totals ||= @catalog.each_with_object(Hash.new(0)) { |info, h| h[info.cefr] += 1 }
    end

    # Evidence-weighted mean effective mastery over some RC codes (practised ones only); nil when none practised.
    def weighted_mean(codes, at)
      rows = codes.select { |c| @states.key?(c) }
      return nil if rows.empty?

      total = rows.sum { |c| @states[c].n }
      return nil if total.zero?

      rows.sum { |c| effective(c, at) * @states[c].n } / total.to_f
    end

    private

    def neutral
      @neutral ||= Estimator.new(catalog: @catalog, states: @states, level: @level, params: @params, neutral_prior: @params.prior.neutral)
    end

    def compute_prior(code)
      level = level_prior(code)
      info = @catalog[code]
      return level unless info

      succ, evidence = group_sums.fetch(info.group, [ 0.0, 0.0 ])
      own = @states[code]
      if own
        succ -= own.succ
        evidence -= own.evidence
      end
      return level if evidence < @params.prior.backoff_min_evidence

      k = @params.prior.sibling_k
      (succ + (k * level)) / (evidence + k)
    end

    # {group => [sum succ, sum succ+fail]} over the practised RCs of each parent.
    def group_sums
      @group_sums ||= @states.each_with_object({}) do |(code, st), acc|
        info = @catalog[code] or next
        sums = (acc[info.group] ||= [ 0.0, 0.0 ])
        sums[0] += st.succ
        sums[1] += st.evidence
      end
    end
  end
end
