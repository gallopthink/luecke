module Content
  # Keeps the pool stocked (AC-23). Triggered ONLY by item-supply shortage for the learners who need a rule-context; a rule-context whose
  # frames are all at their quota is reported as `exhausted` (a linguist to-do) and never gets a spec, so money is not spent on it.
  class TopUp
    Plan = Struct.new(:specs, :exhausted, :low, keyword_init: true)

    attr_reader :exhausted

    def initialize(registry: Grammar::Registry.current, settings: Settings.current, budget: nil, client: nil)
      @registry = registry
      @settings = settings
      @budget = budget || Budget.new(settings: settings)
      @client = client
      @view = PoolView.new
      @planner = SpecPlanner.new(registry: registry, view: @view)
      @exhausted = []
    end

    # claude when a key, a price and budget exist; mock when allowed; else nil (nothing to do).
    def provider(now: Time.current)
      return nil unless @settings[:topup_enabled]

      key = Settings.api_key
      # Both the generator and the verifier model need a price: an unpriced verifier would leave every candidate unverified.
      priced = [ @settings.dig(:claude, :model), @settings.dig(:claude, :verifier_model) ].all? { |m| m && @settings[:prices].key?(m) }
      return :claude if key && priced && !@budget.exhausted?

      @settings[:mock_fallback] ? :mock : nil
    end

    # -> Plan{specs, exhausted, low}. specs are ordered by demand.
    def plan(now = Time.current, provider: self.provider(now: now))
      @exhausted = []
      return Plan.new(specs: [], exhausted: [], low: {}) unless provider

      low = low_supply(now)
      specs = low.flat_map { |code, unseen| specs_for(code, unseen, provider: provider, now: now) }
      Plan.new(specs: specs, exhausted: @exhausted.dup, low: low)
    end

    # On-demand request for one rule-context (the selector's supply fallback, `Learning::TopUp`): one batch of specs without the global scan.
    # Frame exhaustion still yields nothing (and is remembered in #exhausted).
    def plan_for(code, now: Time.current, provider: self.provider(now: now), count: nil)
      @exhausted = []
      return [] unless provider && @registry.taxonomy.rc(code)

      unseen = ::Exercise.status_active.where(primary_rule_context_id: ::RuleContext.where(code: code).select(:id)).count
      specs_for(code, [ unseen, @settings[:low_water] - 1 ].min, provider: provider, now: now, count: count)
    end

    # Executes specs one by one. Returns the umbrella GenerationRuns.
    def run(specs, provider:)
      generator = provider == :claude ? Generators::Claude.new(client: @client, budget: @budget, registry: @registry, view: @view, settings: @settings) : Generators::Mock.new(registry: @registry)
      verifier = provider == :claude ? Generators::Claude::Verifier.new(client: @client, budget: @budget, settings: @settings) : nil
      specs.map { |spec| run_one(spec, provider, generator, verifier) }
    end

    private

    def specs_for(code, unseen, provider:, now:, count: nil)
      need = @settings[:low_water] - unseen
      usable = unsaturated_frames(code)
      if usable.empty?
        @exhausted << code
        return []
      end
      n_specs = provider == :claude ? [ (need.to_f / @settings[:batch_size]).ceil, 1 ].max : [ (need / 2.0).ceil, 6 ].min
      per_spec = provider == :claude ? [ need, @settings[:batch_size] ].min : 1
      per_spec = count if count
      @planner.for_rc(code, specs: [ n_specs, usable.size ].min, count: per_spec, seed: Zlib.crc32("#{code}:#{now.to_i / 1800}"), avoid_lemmas: recent_heads(code),
                           frame_driven: true, only_frames: usable.map(&:id))
    end

    def run_one(spec, provider, generator, verifier)
      rc = ::RuleContext.find_by(code: spec.primary_rc)
      run = ::GenerationRun.create!(provider: provider.to_s, model: generator.model, kind: "topup", rule_context: rc, spec: spec.to_h, requested: spec.count,
                                    budget_day: @budget.day, started_at: Time.current)
      reasons = Hash.new(0)
      accepted = 0
      begin
        gen = generator.generate(spec)
      rescue Budget::Exhausted, Budget::NoPrice => e
        run.update!(status: "skipped_budget", error: e.message[0, 500], finished_at: Time.current)
        return run
      rescue Generators::Claude::Error => e
        run.update!(status: "failed", error: "#{e.class}: #{e.message}"[0, 500], finished_at: Time.current)
        return run
      end
      gen.candidates.each do |cand|
        ctx = Validators::Context.new(registry: @registry, spec: spec, source: provider, view: @view, verifier: verifier, settings: @settings)
        report = Validators::Pipeline.run(cand, ctx)
        begin
          ex = Pool.insert!(cand, report, run: run, source: provider, spec: spec)
          accepted += 1 if report.ok? && ex
        rescue Pool::Duplicate
          reasons["duplicate"] += 1
          next
        end
        reasons[report.reason] += 1 unless report.ok?
      end
      run.update!(status: "succeeded", generated: gen.candidates.size, accepted: accepted, rejected: gen.candidates.size - accepted, rejection_reasons: reasons,
                  input_tokens: gen.usage[:input_tokens].to_i, output_tokens: gen.usage[:output_tokens].to_i,
                  cost_micros: gen.cost_micros.to_i + verifier&.cost_micros.to_i, finished_at: Time.current)
      run
    end

    def active_learner_ids(now)
      ::Attempt.where(answered_at: (now - @settings[:active_learner_days].days)..).distinct.pluck(:user_id)
    end

    # { rc_code => min unseen servable count among the learners who need that rule-context }
    def low_supply(now)
      rcs = ::RuleContext.active.to_a
      servable = ::Exercise.status_active.group(:primary_rule_context_id).count
      learners = active_learner_ids(now)
      seen = seen_counts(learners)
      needers = needers_by_rc(learners, rcs, now)
      low = {}
      rcs.each do |rc|
        unseen = if learners.empty?
          servable.fetch(rc.id, 0)
        else
          who = needers.fetch(rc.id, nil)
          next if who.blank?

          who.map { |u| servable.fetch(rc.id, 0) - seen.fetch([ u, rc.id ], 0) }.min
        end
        low[rc.code] = unseen if unseen < @settings[:low_water]
      end
      low.sort_by { |code, unseen| [ unseen, code ] }.to_h
    end

    def seen_counts(learners)
      return {} if learners.empty?

      ::Attempt.where(user_id: learners).joins(:exercise).merge(::Exercise.status_active)
               .group(:user_id, "exercises.primary_rule_context_id").distinct.count("attempts.exercise_id")
    end

    # learners that need an RC: due or weak mastery, or a frontier RC (never attempted, all prerequisites attempted).
    def needers_by_rc(learners, rcs, now)
      return {} if learners.empty?

      rows = ::UserMastery.where(user_id: learners).to_a
      by_user = rows.group_by(&:user_id)
      by_code = rcs.index_by(&:code)
      out = Hash.new { |h, k| h[k] = [] }
      learners.each do |u|
        mine = (by_user[u] || []).index_by(&:rule_context_id)
        attempted = mine.select { |_id, m| m.n_attempts.positive? }.keys.to_set
        rcs.each do |rc|
          m = mine[rc.id]
          need = if m
            (m.due_at && m.due_at <= now) || m.evidence_fail > m.evidence_succ
          else
            Array(rc.prerequisites).all? { |pc| (pre = by_code[pc]) ? attempted.include?(pre.id) : true }
          end
          out[rc.id] << u if need
        end
      end
      out
    end

    def recent_heads(code)
      rc_id = ::RuleContext.where(code: code).pick(:id)
      ::Exercise.where(primary_rule_context_id: rc_id).order(id: :desc).limit(@settings[:recent_head_lemmas]).pluck(:head_lemma).compact.uniq
    end

    # Frames of the RC that can still take an item without breaking the per-frame share.
    def unsaturated_frames(code)
      counts = @view.frame_counts(code)
      total = counts.values.sum + 1
      limit = [ 1, (@settings[:frame_share_max] * total).floor ].max
      lvl = Grammar::Data::CEFR.index(@registry.taxonomy.rc(code).cefr)
      @registry.frames.for_rc(code).select { |f| Grammar::Data::CEFR.index(f.cefr) <= lvl + 1 && counts.fetch(f.id, 0) + 1 <= limit }
    end
  end
end
