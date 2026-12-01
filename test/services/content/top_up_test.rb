require "test_helper"

class Content::TopUpTest < ActiveSupport::TestCase
  include Builders

  RC = "ART.DAT.M.DEF".freeze

  setup do
    sync_rule_contexts!
    Attempt.update_all(answered_at: 1.year.ago) # fixture learners are not active learners here
  end

  def fill(code, n, seed: 1) = Content::MockFiller.new(per_rc: n, seed: seed).call(rc_codes: [ code ])

  def top_up(**settings)
    base = Content::Settings.current.merge(settings)
    Content::TopUp.new(settings: base)
  end

  test "provider: claude needs a key, a price and budget; otherwise the mock fallback; disabled means nothing" do
    assert_equal :mock, Content::TopUp.new.provider
    with_claude_env(budget: 0.5) { assert_equal :claude, Content::TopUp.new.provider }
    with_claude_env(budget: 0.5, prices: {}) { assert_equal :mock, Content::TopUp.new.provider }
    with_claude_env(budget: 0.0) { assert_equal :mock, Content::TopUp.new.provider }
    ClimateControl.modify(CONTENT_MOCK_FALLBACK: "0") { assert_nil Content::TopUp.new.provider }
    ClimateControl.modify(TOPUP_ENABLED: "0") { assert_nil Content::TopUp.new.provider }
  end

  test "plan without learners lists every empty rule-context as low, ordered by shortage, with frame-driven specs" do
    plan = top_up.plan(Time.current, provider: :claude)
    assert_equal ::RuleContext.active.count, plan.low.size
    spec = plan.specs.detect { |s| s.primary_rc == RC }
    assert spec
    assert spec.frame_id.present?, "Claude specs are frame-driven (13.4)"
    assert_operator spec.count, :<=, 8
    assert_includes registry.frames.for_rc(RC).map(&:id), spec.frame_id
    claude_frames = plan.specs.select { |s| s.primary_rc == RC }.map(&:frame_id)
    assert_equal claude_frames.uniq, claude_frames, "varied frames within one rule-context"
  end

  test "a rule-context with enough unseen supply is not planned" do
    fill(RC, 22)
    assert_operator Exercise.status_active.where(primary_rule_context: RuleContext.find_by!(code: RC)).count, :>=, 20
    plan = top_up.plan(Time.current, provider: :mock)
    assert_not_includes plan.low.keys, RC
    assert_empty plan.specs.select { |s| s.primary_rc == RC }
  end

  test "a learner who has seen most of the pool makes the rule-context low even though the pool is large" do
    code = registry.taxonomy.rcs.detect { |r| r.prerequisites.empty? && r.cefr == "A1" }.code
    fill(code, 22)
    assert_not_includes top_up.plan(Time.current, provider: :mock).low.keys, code
    user = create_guest
    ex = Exercise.status_active.where(primary_rule_context: RuleContext.find_by!(code: code)).limit(6).to_a
    ex.each { |e| create_attempt(user, exercise: e, points: 0) }
    plan = top_up.plan(Time.current, provider: :mock)
    servable = Exercise.status_active.where(primary_rule_context: RuleContext.find_by!(code: code)).count
    assert_equal servable - 6, plan.low[code]
    assert(plan.specs.any? { |s| s.primary_rc == code })
  end

  # Puts at least one active item of every frame of the rule-context into the pool (the mock is deterministic per seed).
  def saturate_frames!(code)
    registry.frames.for_rc(code).each do |f|
      1.upto(40) do |seed|
        sp = Content::Spec.new(rc_codes: [ code ], cefr: registry.taxonomy.rc(code).cefr, frame_id: f.id, count: 1, seed: seed)
        cand = Content::Generators::Mock.new.generate(sp).candidates.first or break
        report = run_pipeline(cand, source: :mock, spec: sp, view: Content::PoolView.new)
        next unless report.ok?

        Content::Pool.insert!(cand, report, source: :mock, spec: sp)
        break
      rescue Content::Pool::Duplicate
        next
      end
    end
  end

  test "frame exhaustion is a linguist to-do: no spec, no spend, listed as exhausted" do
    code = registry.taxonomy.rcs.map(&:code).min_by { |c| registry.frames.for_rc(c).size.nonzero? || 999 }
    saturate_frames!(code)
    present = Exercise.status_active.where(primary_rule_context: RuleContext.find_by!(code: code)).distinct.pluck(:frame_id)
    assert_equal registry.frames.for_rc(code).map(&:id).sort, present.sort, "every frame has an item"
    plan = top_up(frame_share_max: 0.0).plan(Time.current, provider: :claude)
    assert_includes plan.exhausted, code
    assert_empty plan.specs.select { |s| s.primary_rc == code }
    assert_includes plan.low.keys, code
    other = top_up.plan(Time.current, provider: :claude)
    assert_not_includes other.exhausted, RC, "an empty rule-context is a supply shortage, not frame exhaustion"
  end

  test "run with the mock provider inserts validated items, records a run, costs nothing and never calls the network" do
    plan = top_up.plan(Time.current, provider: :mock)
    specs = plan.specs.select { |s| s.primary_rc == RC }.first(2)
    runs = top_up.run(specs, provider: :mock)
    assert_equal 2, runs.size
    runs.each do |r|
      assert_equal "succeeded", r.status
      assert_equal "mock", r.provider
      assert_equal 0, r.cost_micros
      assert_equal r.generated - r.rejected, r.accepted
    end
    assert_operator Exercise.status_active.where(source: "mock").count, :>, 0
    # rows the validators rejected never reach the second pass; every row that can be served is marked unverified
    assert_equal true, Exercise.where(source: "mock").where.not(status: "rejected").all?(&:unverified)
    assert_not_requested :post, CLAUDE_URL
  end

  test "run with claude and no budget skips the call and records skipped_budget" do
    plan = top_up.plan(Time.current, provider: :claude)
    spec = plan.specs.detect { |s| s.primary_rc == RC }
    runs = with_claude_env(budget: 0.000001) { Content::TopUp.new.run([ spec ], provider: :claude) }
    assert_equal "skipped_budget", runs.first.status
    assert_not_requested :post, CLAUDE_URL
  end

  test "a Claude failure marks the run failed and the batch continues with the next spec" do
    plan = top_up.plan(Time.current, provider: :claude)
    specs = plan.specs.select { |s| s.primary_rc == RC }.first(2)
    stub_claude({ status: 401, body: "{}" })
    runs = with_claude_env(budget: 0.5) { Content::TopUp.new.run(specs, provider: :claude) }
    assert_equal %w[failed failed], runs.map(&:status)
    assert_match(/Unauthorized/, runs.first.error)
  end
end
