require "test_helper"

# A turbo round mixes in the rule it gets confused with, every third sentence (owner, 2026-12-13: "not a single Ihnen, 100% Akkusativ").
class TurboContrastTest < ActiveSupport::TestCase
  test "every third slot goes to the look-alike rule" do
    assert_equal %w[A A B A A B A A B A], (1..10).map { |i| Learning::Turbo.target_for("A", "B", i) }
    assert_equal %w[A A A], (1..3).map { |i| Learning::Turbo.target_for("A", nil, i) }
  end
end
