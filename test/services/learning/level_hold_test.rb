require "test_helper"

class LevelHoldTest < ActiveSupport::TestCase
  def est(level, score) = Learning::PlacementMath::Estimate.new(level: level, score: score, confidence: 1.0, reliable: true)

  test "a small dip keeps the reached level, a clear fall lowers it, a rise is immediate" do
    params = Learning::Config.params
    assert_equal "A2", Learning::Placement.hold_level("A2", est("A1", 1.9), params).level
    assert_equal "A1", Learning::Placement.hold_level("A2", est("A1", 1.5), params).level
    assert_equal "B1", Learning::Placement.hold_level("A2", est("B1", 3.0), params).level
    assert_equal "A1", Learning::Placement.hold_level("A1", est("A1", 0.4), params).level
  end
end
