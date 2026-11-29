require "test_helper"

class PlacementCoverageTest < ActiveSupport::TestCase
  PM = Learning::PlacementMath

  def rows(cefr, count, eff: 0.8, n: 3) = Array.new(count) { { cefr: cefr, n: n, eff: eff } }

  test "a few good rules do not make a level: coverage limits the level and the progress" do
    totals = { "A1" => 40, "A2" => 40, "B1" => 51, "B2" => 40, "C1" => 20 }
    r = rows("A1", 12) + rows("A2", 12) + rows("B1", 6)
    est = PM.estimate(r, attempts: 60, totals: totals)
    assert_equal "A2", est.level
    assert_operator est.score, :<, 3.0
    assert_operator est.score, :>, 2.0
    assert_operator est.score, :<, 2.5 # 6 of the 13 B1 rules needed: under half way
    legacy = PM.estimate(r, attempts: 60)
    assert_equal "B1", legacy.level
  end

  test "a reached level is held while its quality holds even if coverage is short" do
    totals = { "A1" => 40, "A2" => 40, "B1" => 51, "B2" => 40, "C1" => 20 }
    r = rows("A1", 12) + rows("A2", 4)
    assert_equal "A1", PM.estimate(r, attempts: 60, totals: totals).level
    assert_equal "A2", PM.estimate(r, attempts: 60, totals: totals, hold_index: 1).level
  end
end
