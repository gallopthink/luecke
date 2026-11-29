require "test_helper"

class MasteryProgressTest < ActiveSupport::TestCase
  test "chart geometry spans the plot area and names the level lines" do
    s = Ui::MasteryScreen.new(trend: [ [ Date.new(2026, 10, 1), 1.2 ], [ Date.new(2026, 10, 8), 2.4 ] ])
    assert s.chart?
    c = s.chart
    assert_equal 40.0, c[:points].first.first
    assert_equal 290.0, c[:points].last.first
    assert_includes c[:lines].map { |l| l[1] }, "A2"
    assert_includes c[:lines].map { |l| l[1] }, "50 %"
  end

  test "position says the level reached and the percent towards the next" do
    assert_equal [ "A2", 40 ], Ui::MasteryScreen.position(2.4)
    assert_equal [ nil, 60 ], Ui::MasteryScreen.position(0.6)
    assert_equal "A2 · 40 %", Ui::MasteryScreen.new.position_text(2.4)
  end

  test "one day of data draws no chart" do
    refute Ui::MasteryScreen.new(trend: [ [ Date.new(2026, 10, 1), 1.2 ] ]).chart?
  end

  test "path percent rounds progress" do
    assert_equal 46, Ui::MasteryScreen.new(path: { progress: 0.456, done: false }).path_percent
  end
end
