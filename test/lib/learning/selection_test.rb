require "test_helper"

# Slot targeting and the acceptance criteria that depend on it: AC-11, 12, 15, 16, 17.
class Learning::SelectionTest < ActiveSupport::TestCase
  include LearningFactory

  Runner = Learning::Simulation::Runner

  # Learner whose answers are scripted per RC: `true`, `false` or a Proc(tier).
  class Scripted
    def initialize(default = true, **by_rc)
      @default = default
      @by_rc = by_rc.transform_keys(&:to_s)
    end
    def answer(rc_code, tier) = @by_rc.fetch(rc_code, @default).then { |v| v.respond_to?(:call) ? v.call(tier) : v }
  end

  setup do
    # These acceptance criteria (AC-15/16/17) describe the fixed 6/3/1 composition, which stays available with challenge.enabled = false.
    # The default, the sweet-spot composition (Learning::Challenge), is tested in challenge_test.rb.
    @params = Learning::Params.default.with(challenge: { enabled: false })
    @catalog = small_catalog
    @pool = memory_pool(@catalog, per_rc: 40, frames: 12)
    @weak = "A.ONE.1"
    @mastered = %w[A.ONE.2 A.ONE.3 A.ONE.4 A.TWO.1 A.TWO.2 B.ONE.1 B.ONE.2]
  end

  def seeded_state(weak: { @weak => [ 0.5, 7 ] }, mastered: @mastered, level: "A2", extra: {})
    states = weak.transform_values { |(s, f)| mastery_state(succ: s, fail: f, last_seen_at: T0, stability: 4.0, tier: 1) }
    mastered.each { |c| states[c] = mastery_state(succ: 12, fail: 1, last_seen_at: T0, stability: 60.0, tier: 3) }
    empty_state(@catalog, states: states.merge(extra), level: level, attempts_count: 60)
  end

  def play(learner, sessions:, state: seeded_state, seed: 1, gap: 86_400.0)
    Runner.new(learner: learner, catalog: @catalog, pool: @pool, seed: seed, start: T0, session_gap: gap, params: @params).run(sessions: sessions, initial_state: state)
  end

  test "the seeded learner of AC-15 really has a weak RC and >= 5 mastered ones" do
    est = seeded_state.estimator(@params)
    assert_operator est.effective(@weak, T0), :<=, 0.35
    assert_operator @mastered.count { |c| est.effective(c, T0) >= 0.75 }, :>=, 5
  end

  test "AC-15: at least 5 of 10 exercises of the session are tagged with the weak RC (answers right or wrong)" do
    [ true, false ].each do |ok|
      10.times do |seed|
        res = play(Scripted.new(true, @weak => ok), sessions: 1, seed: seed)
        assert_equal 10, res.items.size
        w = res.items.count { |i| i.rc_code == @weak }
        assert_operator w, :>=, 5, "seed #{seed} (W answered #{ok}): #{res.items.map(&:rc_code).tally}"
      end
    end
  end

  test "AC-15: the guarantee is ceil(5/6 * drill slots) of the drill picks" do
    res = play(Scripted.new(@weak => false), sessions: 1)
    drills = res.items.select { |i| i.kind == "drill" }
    assert_equal 6, drills.size
    assert_operator drills.count { |i| i.rc_code == @weak }, :>=, 5
  end

  test "AC-15: with several weak RCs the weak set gets the guaranteed picks and the weakest receives the most" do
    weak = { "A.ONE.1" => [ 0.2, 9 ], "A.ONE.2" => [ 0.5, 6 ], "A.TWO.1" => [ 0.8, 5 ] }
    state = seeded_state(weak: weak, mastered: %w[A.ONE.3 A.ONE.4 A.TWO.2 A.TWO.3 B.ONE.1 B.ONE.2])
    est = state.estimator(@params)
    assert_equal %w[A.ONE.1 A.ONE.2 A.TWO.1], %w[A.ONE.1 A.ONE.2 A.TWO.1].sort_by { |c| est.effective(c, T0) }
    res = play(Scripted.new(false), sessions: 1, state: state)
    counts = res.items.map(&:rc_code).tally
    in_set = weak.keys.sum { |c| counts.fetch(c, 0) }
    assert_operator in_set, :>=, 5
    assert_equal counts.slice(*weak.keys).values.max, counts["A.ONE.1"], counts.inspect
  end

  test "the guarantee moves to the next weakest when the weakest becomes secure mid-session" do
    weak = { "A.ONE.1" => [ 12, 0.5 ], "A.ONE.2" => [ 0.5, 6 ] } # A.ONE.1 is now secure, A.ONE.2 weak
    state = seeded_state(weak: weak, mastered: %w[A.ONE.3 A.TWO.1])
    item = Learning::Served.new(exercise_id: "e", rc_code: "A.ONE.1", frame_id: "f", head_lemma: "l", domain: "d", register: "r", tier: 1, slot_kind: "drill")
    ctx = Learning::SessionContext.new(key: 1, items: [ item ], focus: %w[A.ONE.1 A.ONE.2], drill_total: 6)
    targets = Learning::TargetPicker.targets(:drill, state: state, session: ctx, rng: Random.new(1), params: @params)
    assert_equal "A.ONE.2", targets.first
    refute_includes targets, "A.ONE.1", "a secure RC is a review candidate, not a drill one"
  end

  test "a weak RC without exercises of its own is still served through its neighbour RCs (they count as supply)" do
    state = seeded_state(weak: { "A.ONE.1" => [ 0.2, 9 ] }, mastered: %w[A.TWO.1 A.TWO.2 A.TWO.3 B.ONE.1 B.ONE.2 B.ONE.3])
    @pool = Learning::MemoryPool.new(@pool.all.reject { |c| c.rc_codes.include?("A.ONE.1") })
    res = play(Scripted.new(false), sessions: 1, state: state)
    mine = res.items.select { |i| i.rc_code == "A.ONE.1" }
    assert_operator mine.size, :>=, 5
    assert(mine.all? { |i| i.fallback == :neighbour })
  end

  test "the weakest RC with no supply at all (not even a neighbour) is skipped for the next weakest" do
    rows = catalog_rows({ "SOLO" => [ "A1", 1 ], "PAIR" => [ "A1", 2 ] })
    rows.each { |r| r[:parent_code] = r[:code] } # no siblings, no prerequisites: nothing to borrow from
    cat = Learning::Catalog.from_rows(rows)
    pool = memory_pool(cat, per_rc: 30)
    pool = Learning::MemoryPool.new(pool.all.reject { |c| c.primary_rc == "SOLO.1" })
    states = { "SOLO.1" => mastery_state(succ: 0.2, fail: 9, last_seen_at: T0), "PAIR.1" => mastery_state(succ: 0.5, fail: 6, last_seen_at: T0) }
    state = empty_state(cat, states: states, level: "A1", attempts_count: 60)
    res = Runner.new(learner: Scripted.new(false), catalog: cat, pool: pool, seed: 1, start: T0, params: @params).run(sessions: 1, initial_state: state)
    refute_includes res.items.map(&:rc_code), "SOLO.1"
    assert_operator res.items.count { |i| i.rc_code == "PAIR.1" }, :>=, 5
  end

  test "AC-16: over 20 sessions drill is 50-65%, frontier 20-35%, review 5-15%; every session has a frontier item and at most 2 review items" do
    catalog = Learning::Catalog.from_taxonomy_file(Rails.root.join("data/grammar/taxonomy.yaml"))
    pool = Learning::Simulation::PoolBuilder.build(catalog, per_rc: 30)
    weak = "ART.DAT.M.DEF"
    mastered = %w[ART.NOM.M.DEF ART.NOM.F.DEF ART.NOM.N.DEF ART.NOM.PL.DEF ART.AKK.M.DEF ART.AKK.F.DEF]
    states = { weak => mastery_state(succ: 0.5, fail: 7, last_seen_at: T0, stability: 4.0) }
    mastered.each { |c| states[c] = mastery_state(succ: 12, fail: 1, last_seen_at: T0, stability: 60.0, tier: 3) }
    state = empty_state(catalog, states: states, level: "A2", attempts_count: 60)
    res = Runner.new(learner: Scripted.new(true, weak => false), catalog: catalog, pool: pool, seed: 2, start: T0, params: @params).run(sessions: 20, initial_state: state)
    kinds = res.items.map(&:kind).tally
    total = res.items.size.to_f
    assert_includes 0.50..0.65, kinds.fetch("drill", 0) / total, kinds.inspect
    assert_includes 0.20..0.35, kinds.fetch("frontier", 0) / total, kinds.inspect
    assert_includes 0.05..0.15, kinds.fetch("review", 0) / total, kinds.inspect
    res.items.group_by(&:session).each_value do |items|
      assert_operator items.count { |i| i.kind == "frontier" }, :>=, 1
      assert_operator items.count { |i| i.kind == "review" }, :<=, 2
    end
  end

  test "AC-17: after four correct answers in a row the next session drills the RC less, and a mastered RC is review, not drill" do
    first = play(Scripted.new(true), sessions: 1)
    n1 = first.items.count { |i| i.rc_code == @weak }
    second = play(Scripted.new(true), sessions: 2)
    n2 = second.items.select { |i| i.session == 1 }.count { |i| i.rc_code == @weak }
    assert_operator n1, :>=, 5
    assert_operator n2, :<, n1, "session 2 drilled #{n2} W items, session 1 #{n1}"
  end

  test "AC-17: W reaches 'secure' after enough correct answers and then leaves the drill pool for the review pool" do
    state = seeded_state
    25.times do |i|
      state = Learning::Selection.apply_outcomes(state, [ { rc_code: @weak, correct: true, weight: 1.0 } ], at: T0 + (i * 3600), params: @params)
    end
    est = state.estimator(@params)
    assert_equal :secure, est.classify(@weak, state.now)
    ctx = Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 6)
    refute_includes Learning::TargetPicker.targets(:drill, state: state, session: ctx, rng: Random.new(1), params: @params), @weak
    assert_includes Learning::TargetPicker.targets(:review, state: state, session: ctx, rng: Random.new(1), params: @params), @weak
  end

  test "AC-11: the first exercise of a new learner is A1" do
    catalog = Learning::Catalog.from_taxonomy_file(Rails.root.join("data/grammar/taxonomy.yaml"))
    pool = Learning::Simulation::PoolBuilder.build(catalog, per_rc: 10)
    10.times do |seed|
      state = empty_state(catalog)
      plan = Learning::Selection.plan_session(state: state, rng: Random.new(seed), params: @params)
      assert_equal [ "placement" ] * 10, plan[:slots]
      ctx = Learning::SessionContext.new(key: seed, items: [], focus: [], drill_total: 0)
      pick = Learning::Selection.pick(state: state, kind: "placement", session: ctx, pool: pool, rng: Random.new(seed), params: @params)
      assert_equal "A1", pick.candidate.cefr
      assert_equal "A1", catalog.fetch(pick.rc_code).cefr
    end
  end

  test "AC-12: a learner answering correctly sees >= 3 rules from >= 2 CEFR levels within 20 exercises and gets a reliable level" do
    catalog = Learning::Catalog.from_taxonomy_file(Rails.root.join("data/grammar/taxonomy.yaml"))
    pool = Learning::Simulation::PoolBuilder.build(catalog, per_rc: 10)
    learner = Scripted.new(true)
    res = Runner.new(learner: learner, catalog: catalog, pool: pool, seed: 3, params: @params).run(sessions: 2)
    first20 = res.items.first(20)
    assert_equal 20, first20.size
    assert(first20.all? { |i| i.kind == "placement" })
    assert_operator first20.map { |i| catalog.fetch(i.rc_code).rule_code }.uniq.size, :>=, 3
    assert_operator first20.map(&:cefr).uniq.size, :>=, 2
    est = res.state.estimator(@params).level_estimate(res.state.now, attempts: 20)
    assert est.reliable
    assert_includes %w[B2 C1], est.level, "an all-correct learner is placed high"
  end

  test "placement avoids the rules of the last two items and climbs quickly" do
    catalog = Learning::Catalog.from_taxonomy_file(Rails.root.join("data/grammar/taxonomy.yaml"))
    pool = Learning::Simulation::PoolBuilder.build(catalog, per_rc: 10)
    res = Runner.new(learner: Scripted.new(true), catalog: catalog, pool: pool, seed: 8, params: @params).run(sessions: 2)
    rules = res.items.first(20).map { |i| catalog.fetch(i.rc_code).rule_code }
    rules.each_with_index do |r, i|
      next if i < 2

      refute_includes rules[(i - 2)...i], r, "item #{i} repeats a rule of the last two: #{rules.inspect}"
    end
    levels = res.items.first(20).map { |i| Learning::Catalog.level_index(i.cefr) }
    assert_operator levels.max, :>=, 3
  end

  test "a miss during placement keeps or lowers the level instead of climbing" do
    catalog = Learning::Catalog.from_taxonomy_file(Rails.root.join("data/grammar/taxonomy.yaml"))
    pool = Learning::Simulation::PoolBuilder.build(catalog, per_rc: 10)
    res = Runner.new(learner: Scripted.new(false), catalog: catalog, pool: pool, seed: 8, params: @params).run(sessions: 1)
    assert_equal [ "A1" ], res.items.map(&:cefr).uniq
  end

  test "the same seed reproduces the same session" do
    a = play(Scripted.new(@weak => false), sessions: 3, seed: 5)
    b = play(Scripted.new(@weak => false), sessions: 3, seed: 5)
    assert_equal a.items.map(&:rc_code), b.items.map(&:rc_code)
    assert_not_equal a.items.map(&:rc_code), play(Scripted.new(@weak => false), sessions: 3, seed: 6).items.map(&:rc_code)
  end

  test "frontier targets respect prerequisites, the level cap and prefer untouched topics" do
    rows = catalog_rows({ "ROOT" => [ "A1", 1 ], "NEXT" => [ "A1", 1 ], "HIGH" => [ "C1", 1 ] }).each { |r| r[:prerequisites] = [] }
    rows.find { |r| r[:code] == "NEXT.1" }[:prerequisites] = [ "ROOT.1" ]
    cat = Learning::Catalog.from_rows(rows)
    ctx = Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 6)
    fresh = empty_state(cat)
    t = Learning::TargetPicker.targets(:frontier, state: fresh, session: ctx, rng: Random.new(1), params: @params)
    assert_equal [ "ROOT.1" ], t, "NEXT needs ROOT; HIGH is far above the level"
    practised = empty_state(cat, states: { "ROOT.1" => mastery_state(succ: 4, fail: 0, n: 4) })
    assert_equal [ "NEXT.1" ], Learning::TargetPicker.targets(:frontier, state: practised, session: ctx, rng: Random.new(1), params: @params)
  end
end
