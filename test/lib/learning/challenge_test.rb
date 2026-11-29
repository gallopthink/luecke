require "test_helper"

# The sweet spot of difficulty (Learning::Challenge, docs/07-adaptive-engine.md "Challenge"): about 85 % right answers per round.
class Learning::ChallengeTest < ActiveSupport::TestCase
  include LearningFactory

  C = Learning::Challenge
  P = Learning::Params.default

  def results(right, of) = Array.new(right, true) + Array.new(of - right, false)

  test "the hard budget follows the recent accuracy: base at the target, fewer below, more above, within min..max" do
    assert_equal P.challenge.hard_base, C.hard_budget([], P), "too little history: base"
    assert_equal 2, C.hard_budget(results(17, 20), P)   # 85 %
    assert_equal 1, C.hard_budget(results(15, 20), P)   # 75 %
    assert_equal 1, C.hard_budget(results(10, 20), P)   # 50 %: never below hard_min
    assert_equal 3, C.hard_budget(results(18, 20), P)   # 90 %
    assert_equal 5, C.hard_budget(results(20, 20), P)   # 100 %
    assert_equal 2, C.hard_budget(results(40, 40).first(20) + results(17, 20), P), "only the last `window` answers count"
  end

  test "hard slots go round robin to a weak rule, a new rule and a focus word; a kind without supply hands its turn on" do
    assert_equal({ drill: 1, frontier: 1, trigger: 0 }, C.allocation(1, avail: { drill: 3, frontier: 5 }, triggers: 3, params: P),
                 "a budget of 1 drills; one new thing per round comes on top")
    assert_equal({ drill: 1, frontier: 1, trigger: 1 }, C.allocation(3, avail: { drill: 3, frontier: 5 }, triggers: 3, params: P))
    assert_equal({ drill: 2, frontier: 2, trigger: 2 }, C.allocation(6, avail: { drill: 3, frontier: 5 }, triggers: 3, params: P))
    assert_equal({ drill: 0, frontier: 2, trigger: 1 }, C.allocation(3, avail: { drill: 0, frontier: 5 }, triggers: 3, params: P),
                 "nothing weak: a strong learner moves on to new material")
    assert_equal({ drill: 3, frontier: 0, trigger: 0 }, C.allocation(3, avail: { drill: 3, frontier: 0 }, triggers: 0, params: P))
  end

  test "a sweet-spot round opens and closes with an easy slot and never puts two hard slots side by side" do
    hard_kinds = %w[drill frontier trigger]
    (1..4).each do |hard|
      20.times do |seed|
        slots = Learning::Plan.build(counts_available: { drill: 3, frontier: 5, review: 4 }, rng: Random.new(seed), triggers: 3, hard: hard)
        assert_equal 10, slots.size
        refute_includes hard_kinds, slots.first, slots.inspect
        refute_includes hard_kinds, slots.last, slots.inspect
        slots.each_cons(2) { |a, b| refute(hard_kinds.include?(a) && hard_kinds.include?(b), "hard #{hard}, seed #{seed}: #{slots.inspect}") }
        assert_operator slots.count("review"), :<=, 1
      end
    end
  end

  test "consolidation serves the due half-known rule-contexts first and leaves the not-due ones alone unless the learner struggles" do
    catalog = small_catalog
    due = mastery_state(succ: 6, fail: 1, last_seen_at: T0 - 86_400, stability: 2.0, tier: 2)
    fresh = mastery_state(succ: 4, fail: 1, last_seen_at: T0 - 600, stability: 30.0, tier: 2)
    weak = mastery_state(succ: 0.5, fail: 7, last_seen_at: T0 - 600, stability: 1.0, tier: 1)
    states = { "A.ONE.1" => due, "A.ONE.2" => fresh, "A.ONE.3" => weak }
    ctx = Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 0)
    fine = empty_state(catalog, states: states, level: "A2", attempts_count: 60).with(results: results(18, 20))
    targets = Learning::TargetPicker.targets(:consolidate, state: fine, session: ctx, rng: Random.new(1), params: P)
    assert_equal "A.ONE.1", targets.first
    refute_includes targets, "A.ONE.3", "a weak rule-context is hard, never a consolidation"
    refute_includes targets, "A.ONE.2", "not due and the learner is doing fine: the slot goes to new material instead"
    struggling = fine.with(results: results(12, 20))
    assert_includes Learning::TargetPicker.targets(:consolidate, state: struggling, session: ctx, rng: Random.new(1), params: P), "A.ONE.2"
  end
end
