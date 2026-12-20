require "test_helper"

# Synthetic learners with known truth run against the real selector. Tolerances are set from measured numbers
# (see docs/07-adaptive-engine.md); seeds are fixed, so the outcome is deterministic.
class Learning::SimulationTest < ActiveSupport::TestCase
  STUDY = Learning::Simulation::Study.new
  # a, d and the mix test describe the fixed 6/3/1 composition (challenge.enabled = false); e is the default sweet-spot composition.
  LEGACY = Learning::Simulation::Study.new(params: Learning::Params.default.with(challenge: { enabled: false }))

  test "a: weak rule-contexts are drilled more than the rest" do
    r = LEGACY.weak_spots(seeds: 4)
    assert_operator r[:ratio], :>=, 2.0, "weak RCs get at least twice the attempts of other RCs"
    assert_operator r[:weak_share_late], :>, r[:weak_share_early], "share of attempts on weak RCs rises once they are discovered"
    assert_operator r[:weak_share_of_drill], :>=, 0.15
  end

  test "b: difficulty advances as the learner masters content" do
    r = STUDY.advancement(seeds: 4)
    # The sweet-spot plan spends most slots on spaced consolidation; against this learner, who never forgets, that cannot pay off, so the
    # estimate climbs more slowly than with the old 6/3/1 plan (0.75 against 2.75 levels in 40 rounds). Against MemoryLearner it lands on
    # the true level (e). The material itself still moves up (frontier CEFR below).
    assert_operator r[:level_s40], :>, r[:level_s5], "level estimate climbs"
    assert_operator r[:frontier_cefr_late], :>=, r[:frontier_cefr_early] + 0.5
    assert_operator r[:tier_late], :>, r[:tier_early]
  end

  test "c: level estimate converges to the true level" do
    # 6 seeds per level (was 3): with 3, one learner of 9 decides the 0.9 bar, and adding rule-contexts (word order, 2026-11-30) moved one B1
    # run two levels up; with 6 the same bar holds (0.94).
    r = STUDY.convergence(seeds: 6, checkpoints: [ 20, 100 ], levels: %w[A2 B1 B2])
    assert_operator r[:overall][100][:within_one], :>=, 0.9
    assert_operator r[:overall][100][:mean_abs_error], :<=, 0.4
    assert_operator r[:overall][20][:within_one], :>=, 0.5 # measured 0.56 with 6 seeds and the word-order rule-contexts (2026-11-30)
  end

  test "selection mix stays close to 6/3/1 with few fallbacks" do
    r = LEGACY.profile(seeds: 2)
    assert_in_delta 0.6, r[:drill], 0.1
    assert_in_delta 0.3, r[:frontier], 0.08
    assert_operator r[:fallback], :<=, 0.06 # the variety windows now also hold on the neighbour path (D-4), which costs a few fallbacks
  end

  test "d: back-to-back sessions keep drilling the weak rule-contexts and keep the 6/3/1 mix (AC-15/16, D-3)" do
    r = LEGACY.back_to_back(seeds: 4, sessions: 12)
    r[:runs].each do |run|
      run[:per_session].each_with_index do |s, i|
        # half of the drill slots at least: the round also mixes in other kinds of exercise and stays with a few cells (Learning::Mix,
        # owner 2026-12-19: "over-indexing on the declension … move more slowly through each case … intersect different types")
        assert_operator s[:focus], :>=, 2, "session #{i + 1}: at least a third of the drill slots go to the weak rule-contexts (was #{s[:focus]}/#{s[:drill]})"
        assert_equal 6, s[:drill], "session #{i + 1}: six drill slots while something is weak"
      end
      assert_operator run[:per_session].first[:weak], :>=, 3, "the engineered weak RC itself gets 3 of 6 in the first session (Learning::Mix leaves room for other kinds)"
      total = run[:items].to_f
      assert_in_delta 0.6, run[:kinds]["drill"] / total, 0.05
      assert_in_delta 0.3, run[:kinds]["frontier"] / total, 0.05
      assert_in_delta 0.1, run[:kinds]["review"] / total, 0.05
    end
  end

  test "e: the sweet spot: about 85 % right, few frustrating rounds, and more is known a week later than with the fixed mix" do
    now = STUDY.sweet_spot(seeds: 3, days: 20)
    old = LEGACY.sweet_spot(seeds: 3, days: 20)
    assert_includes 0.77..0.9, now[:accuracy], now.inspect
    assert_operator now[:frustrating_rounds], :<=, 0.2, now.inspect
    assert_operator now[:accuracy], :>, old[:accuracy] + 0.01, "old #{old.inspect}"
    assert_operator now[:solid_week_later], :>, old[:solid_week_later], "old #{old.inspect}"
    assert_operator now[:knowledge_week_later], :>=, old[:knowledge_week_later] - 0.01, "old #{old.inspect}"
  end
end
