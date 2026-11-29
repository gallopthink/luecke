module Content
  # Hard daily cost cap for every paid call (generate, verify). docs/02-architecture.md ADR-7 rev 2:
  #   * per-model price table (LLM_PRICES); a model without a price is never called
  #   * a reservation is written BEFORE the call (worst case: estimated input + max output tokens)
  #   * ONE reservation per HTTP attempt (a retry reserves again), so retries can never bill more than was reserved
  #   * success settles the reservation to the real cost; timeouts, 5xx and 529 KEEP the reservation (the call may have been billed);
  #     errors listed in `release_on:` (400/401/403/429: rejected before any generation) release it to zero
  #   * the reaper turns reservations that stayed `running` too long into `failed` (still counted)
  class Budget
    class Exhausted < StandardError; end
    class NoPrice < StandardError; end

    PAID_KINDS = %w[generate verify].freeze

    attr_reader :day

    def initialize(day: Time.zone.today, settings: Settings.current)
      @day = day
      @settings = settings
    end

    def cap_micros = (Float(@settings.dig(:budget, :daily_usd)) * 1_000_000).round

    def spent_micros = ::GenerationRun.where(budget_day: day, kind: PAID_KINDS).sum(:cost_micros)

    def remaining_micros = [ cap_micros - spent_micros, 0 ].max

    def remaining_usd = remaining_micros / 1_000_000.0

    def exhausted? = remaining_micros <= 0

    def price(model)
      @settings.dig(:prices, model.to_s) or raise NoPrice, "no price configured for model #{model.inspect} (set LLM_PRICES)"
    end

    # micros = tokens x USD-per-million-tokens (1 token at 1 USD/Mtok = 1 micro-USD), rounded up.
    def cost_micros(model, input_tokens:, output_tokens:)
      p = price(model)
      (input_tokens * p[:in_usd_per_mtok] + output_tokens * p[:out_usd_per_mtok]).ceil
    end

    def estimate_micros(model, prompt_chars:, max_output_tokens:)
      cost_micros(model, input_tokens: (prompt_chars / 3.0).ceil + 200, output_tokens: max_output_tokens)
    end

    # Reserve, run the block, settle. The block returns { input_tokens:, output_tokens: } (or nil: nothing was billed).
    def with_reservation(kind:, model:, estimate_micros:, rule_context: nil, spec: nil, requested: 0, release_on: [])
      run = reserve!(kind: kind, model: model, estimate_micros: estimate_micros, rule_context: rule_context, spec: spec, requested: requested)
      begin
        usage = yield(run)
      rescue Exception => e # rubocop:disable Lint/RescueException -- the reservation must be kept for every kind of failure
        fail!(run, e, release: Array(release_on).any? { |k| e.is_a?(k) })
        raise
      end
      settle!(run, usage) if usage
      run
    end

    def reserve!(kind:, model:, estimate_micros:, rule_context: nil, spec: nil, requested: 0)
      raise ArgumentError, "kind must be one of #{PAID_KINDS}" unless PAID_KINDS.include?(kind.to_s)

      price(model)
      refusal = nil
      run = ::GenerationRun.transaction do
        lock_budget!
        if spent_micros + estimate_micros > cap_micros
          refusal = "daily budget #{cap_micros / 1_000_000.0} USD would be exceeded (spent #{spent_micros / 1_000_000.0}, need #{estimate_micros / 1_000_000.0})"
          nil
        else
          ::GenerationRun.create!(provider: "claude", model: model, kind: kind, status: "running", budget_day: day, rule_context: rule_context, spec: spec&.to_h,
                                  requested: requested, cost_micros: estimate_micros, started_at: Time.current)
        end
      end
      return run if run

      ::GenerationRun.create!(provider: "claude", model: model, kind: kind, status: "skipped_budget", budget_day: day, rule_context: rule_context,
                              spec: spec&.to_h, requested: requested, started_at: Time.current, finished_at: Time.current)
      raise Exhausted, refusal
    end

    def settle!(run, usage)
      input = usage[:input_tokens].to_i
      output = usage[:output_tokens].to_i
      run.update!(status: "succeeded", input_tokens: input, output_tokens: output, cost_micros: cost_micros(run.model, input_tokens: input, output_tokens: output),
                  finished_at: Time.current)
      run
    end

    # The reservation stays as the cost: a timed-out request may still have been billed. `release: true` (the API rejected the
    # request, nothing was generated) frees it.
    def fail!(run, error, release: false)
      run.update!(status: "failed", error: "#{error.class}: #{error.message}"[0, 500], finished_at: Time.current,
                  **(release ? { cost_micros: 0 } : {}))
      run
    end

    # Reservations that never settled (process died, request hung) become failed; their cost stays counted.
    def self.reap!(older_than: Settings.current.dig(:budget, :reaper_after_minutes).to_i.minutes, now: Time.current)
      stale = ::GenerationRun.where(status: "running").where(started_at: ...(now - older_than))
      n = 0
      stale.find_each do |run|
        run.update!(status: "failed", error: "reaped: still running after #{(older_than / 60).to_i} minutes", finished_at: now)
        n += 1
      end
      n
    end

    private

    def lock_budget!
      conn = ::GenerationRun.connection
      conn.execute("SELECT pg_advisory_xact_lock(7461001)") if conn.adapter_name.match?(/postg/i)
      # SQLite: Rails opens write transactions IMMEDIATE, so concurrent reservations serialize on the database lock.
    end
  end
end
