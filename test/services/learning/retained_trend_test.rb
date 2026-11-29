require "test_helper"

# The trend chart can dip: its points use the retention-decayed mastery stored with each daily snapshot (user report, long pause).
class Learning::RetainedTrendTest < ActiveSupport::TestCase
  test "the same practice shows a lower retained score once forgetting has pulled the stored mastery down" do
    user = Identity.find_by_email("mara@example.org").user
    states = Learning::MasteryStore.load(user)
    assert_operator states.size, :>=, 1, "fixture user has practised rule-contexts"
    fresh = ProgressSnapshot.new(user_id: user.id, day: Date.current - 14, level: "A1", level_score: 2.0, attempts: 40, mastery: states.keys.to_h { |c| [ c, 0.95 ] })
    after_pause = ProgressSnapshot.new(user_id: user.id, day: Date.current, level: "A1", level_score: 2.0, attempts: 40, mastery: states.keys.to_h { |c| [ c, 0.45 ] })
    high = Learning::ProgressSnapshotter.retained_score(fresh, states: states)
    low = Learning::ProgressSnapshotter.retained_score(after_pause, states: states)
    assert_operator low, :<, high
  end

  test "the strengths trend is built from retained scores, oldest first" do
    user = Identity.find_by_email("mara@example.org").user
    ProgressSnapshot.where(user_id: user.id).delete_all
    ProgressSnapshot.create!(user_id: user.id, day: Date.current - 3, level: "A1", level_score: 1.2, attempts: 20, mastery: {})
    trend = Learning::ProgressSnapshotter.retained_trend(user, days: 7)
    assert_equal [ Date.current - 3 ], trend.map(&:first)
    assert_in_delta 1.2, trend.first.last, 1e-9, "a snapshot without stored mastery falls back to its level score"
  end
end
