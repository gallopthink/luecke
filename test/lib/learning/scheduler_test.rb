require "test_helper"

class Learning::SchedulerTest < ActiveSupport::TestCase
  include LearningFactory

  S = Learning::Scheduler

  test "never practised: no due date, never due" do
    assert_nil S.due_at(nil)
    refute S.due?(nil, T0)
  end

  test "due exactly at last_seen + S*log2(1/theta)" do
    s = mastery_state(succ: 2, fail: 0, stability: 4.0)
    due = S.due_at(s)
    refute S.due?(s, due - 1)
    assert S.due?(s, due)
  end

  test "overdue factor grows with lateness in units of stability and is capped" do
    s = mastery_state(succ: 2, fail: 0, stability: 2.0)
    due = S.due_at(s)
    assert_equal 0.0, S.overdue_factor(s, due - 1.hour)
    assert_in_delta 1.0, S.overdue_factor(s, due + 2.days), 1e-6
    assert_in_delta 3.0, S.overdue_factor(s, due + 100.days), 1e-9
  end

  test "priority: weaker and more overdue come first" do
    s = mastery_state(succ: 2, fail: 0, stability: 2.0)
    late = S.due_at(s) + 4.days
    assert_operator S.priority(s, 0.3, late), :>, S.priority(s, 0.7, late)
    assert_operator S.priority(s, 0.5, late), :>, S.priority(s, 0.5, S.due_at(s) - 1)
  end
end
