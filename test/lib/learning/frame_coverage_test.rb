require "test_helper"

class Learning::FrameCoverageTest < ActiveSupport::TestCase
  test "the shipped file gives the window min(15, frames_band - 1)" do
    cov = Learning::FrameCoverage.shipped
    assert_equal 15, cov.window("ADJ.AKK.F.WEAK")
    assert_equal 15, cov.window("ADJ.GEN.N.STRONG")  # every RC has >= 16 band frames since the build phase
    assert_equal 2, Learning::FrameCoverage.new("X" => { "frames_band" => 3 }).window("X")
    assert_nil cov.window("NOT.A.RC")
  end

  test "every shipped entry is consistent with the formula" do
    YAML.safe_load_file(Rails.root.join("data/grammar/frame_coverage.yaml")).fetch("coverage").each do |code, e|
      assert_equal [ 15, e["frames_band"] - 1 ].min, Learning::FrameCoverage.shipped.window(code), code
    end
  end

  test "window from a pool-derived frame count" do
    assert_equal 0, Learning::FrameCoverage.window_for_count(1)
    assert_equal 3, Learning::FrameCoverage.window_for_count(4)
    assert_equal 15, Learning::FrameCoverage.window_for_count(40)
  end

  test "a missing file is an empty coverage" do
    assert_nil Learning::FrameCoverage.load_file("/nonexistent.yaml").window("X")
  end
end
