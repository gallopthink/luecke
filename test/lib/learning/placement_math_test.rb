require "test_helper"

class Learning::PlacementMathTest < ActiveSupport::TestCase
  PM = Learning::PlacementMath

  test "a new learner starts at A1 (AC-11)" do
    assert_equal "A1", PM.target_level([])
  end

  test "two correct answers climb one level; a miss resets the streak" do
    assert_equal "A2", PM.target_level([ true, true ])
    assert_equal "A1", PM.target_level([ true, false, true ])
    assert_equal "B1", PM.target_level([ true ] * 4)
    assert_equal "C1", PM.target_level([ true ] * 20)
  end

  test "two misses in the last three step down, one miss only stays" do
    assert_equal "A2", PM.target_level([ true, true, false ])
    assert_equal "A1", PM.target_level([ true, true, false, false ])
    assert_equal "A1", PM.target_level([ false, false, false ])
  end

  test "estimate: highest level whose mean passes with the lower levels intact" do
    rows = [ { cefr: "A1", n: 4, eff: 0.8 }, { cefr: "A2", n: 4, eff: 0.75 }, { cefr: "B1", n: 3, eff: 0.7 }, { cefr: "B2", n: 3, eff: 0.4 } ]
    e = PM.estimate(rows, attempts: 14)
    assert_equal "B1", e.level
    refute e.reliable
    assert_in_delta 14 / 20.0, e.confidence, 1e-9
    assert_operator e.score, :>, 3.0
    assert_operator e.score, :<, 4.0
  end

  test "a weak lower level blocks the levels above it" do
    rows = [ { cefr: "A1", n: 5, eff: 0.4 }, { cefr: "A2", n: 5, eff: 0.9 } ]
    assert_equal "A1", PM.estimate(rows, attempts: 25).level
  end

  test "drilling one weak RC cannot swamp the level mean (weight cap)" do
    rows = [ { cefr: "A1", n: 40, eff: 0.2 }, { cefr: "A1", n: 3, eff: 0.9 }, { cefr: "A1", n: 3, eff: 0.9 }, { cefr: "A1", n: 3, eff: 0.9 },
             { cefr: "A2", n: 3, eff: 0.8 } ]
    assert_equal "A2", PM.estimate(rows, attempts: 52).level
  end

  test "levels with fewer than the minimum attempts do not qualify; reliability needs 20 attempts" do
    assert_equal "A1", PM.estimate([ { cefr: "A1", n: 3, eff: 0.9 }, { cefr: "B1", n: 1, eff: 0.95 } ], attempts: 4).level
    assert PM.estimate([], attempts: 20).reliable
    refute PM.estimate([], attempts: 19).reliable
    assert_equal "A1", PM.estimate([], attempts: 0).level
  end
end
