module Content
  # rake pool:fill_mock: tops every rule-context up to PER_RC active items with mock content, offline and deterministic.
  class MockFiller
    Result = Struct.new(:created, :rejected, :exhausted, :runs, keyword_init: true)
    MAX_ROUNDS = 60
    DEAD_AFTER = 2 # a frame that yields nothing this often is not offered again in the same fill

    def initialize(registry: Grammar::Registry.current, per_rc: 40, batch: 8, seed: 1)
      @registry = registry
      @per_rc = per_rc
      @batch = batch
      @seed = seed
      @mock = Generators::Mock.new(registry: registry)
      @view = PoolView.new
      @planner = SpecPlanner.new(registry: registry, view: @view)
    end

    def call(rc_codes: nil, out: nil)
      res = Result.new(created: 0, rejected: Hash.new(0), exhausted: [], runs: 0)
      codes = rc_codes || @registry.taxonomy.rcs.map(&:code)
      codes.each do |code|
        rc_row = ::RuleContext.find_by(code: code) or next
        fill_rc(code, rc_row, res)
        out&.call("#{code}: #{active(rc_row)} active")
      end
      res
    end

    private

    def last_frame(rc_row) = ::Exercise.where(primary_rule_context_id: rc_row.id).order(:id).last&.frame_id

    def active(rc_row) = ::Exercise.status_active.where(primary_rule_context_id: rc_row.id).count

    def fill_rc(code, rc_row, res)
      round = 0
      stalled = 0
      misses = Hash.new(0)
      while active(rc_row) < @per_rc && round < MAX_ROUNDS && stalled < 3
        round += 1
        before = active(rc_row)
        last = ::Exercise.where(primary_rule_context_id: rc_row.id).order(:id).last&.frame_id
        dead = misses.select { |_, n| n >= DEAD_AFTER }.keys
        specs = @planner.for_rc(code, specs: 6, count: 1, seed: stable_seed(code, round), frame_driven: true, after_frame: last, avoid_frames: dead)
        break if specs.empty?

        specs.each do |spec|
          next if specs.size > 1 && spec.frame_id == last_frame(rc_row) # consecutive items of one rule-context never share a frame

          misses[spec.frame_id] += 1 if run_batch(spec, rc_row, res).zero?
        end
        stalled = active(rc_row) == before ? stalled + 1 : 0
      end
      res.exhausted << code if active(rc_row) < @per_rc
    end

    def stable_seed(code, round) = Zlib.crc32("#{code}:#{@seed}:#{round}")

    def run_batch(spec, rc_row, res)
      run = ::GenerationRun.create!(provider: "mock", kind: "seed_fill", rule_context_id: rc_row.id, spec: spec.to_h, status: "running", requested: spec.count,
                                    budget_day: Date.current, started_at: Time.current)
      gen = @mock.generate(spec)
      reasons = Hash.new(0)
      accepted = 0
      gen.candidates.each do |cand|
        ctx = Validators::Context.new(registry: @registry, spec: spec, source: :mock, view: @view)
        report = Validators::Pipeline.run(cand, ctx)
        begin
          ex = Pool.insert!(cand, report, run: run, source: :mock, spec: spec)
          accepted += 1 if report.ok? && ex
        rescue Pool::Duplicate
          reasons["duplicate"] += 1
          next
        end
        reasons[report.reason] += 1 unless report.ok?
      end
      run.update!(status: "succeeded", generated: gen.candidates.size, accepted: accepted, rejected: gen.candidates.size - accepted,
                  rejection_reasons: reasons, finished_at: Time.current)
      res.created += accepted
      res.runs += 1
      reasons.each { |k, v| res.rejected[k] += v }
      accepted
    end
  end
end
