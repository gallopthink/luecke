require "test_helper"

# A sentence answered wrong comes back as it is: after two other rounds, then the next morning and 3 days later.
class Learning::RetryQueueTest < ActiveSupport::TestCase
  Q = Learning::RetryQueue

  setup { @now = Time.zone.parse("2026-12-01 20:00") }

  test "a missed sentence is due the next day after two other completed rounds, not the same day (owner, 2026-12-20)" do
    rows = [ [ 1, false, @now - 2.hours ] ]
    assert_empty Q.due_from(rows, [ @now - 1.hour ], now: @now)
    assert_empty Q.due_from(rows, [ @now - 90.minutes, @now - 1.hour ], now: @now), "the same day its answer is just remembered"
    assert_equal [ 1 ], Q.due_from(rows, [ @now - 90.minutes, @now - 1.hour ], now: @now + 1.day)
  end

  test "after the miss: right once -> back the next morning, right twice -> 3 days later, right three times -> done" do
    once = [ [ 1, false, @now - 3.days ], [ 1, true, @now - 2.hours ] ]
    next_morning = ((@now - 2.hours).to_date + 1).in_time_zone.beginning_of_day
    assert_empty Q.due_from(once, [], now: next_morning - 1.minute)
    assert_equal [ 1 ], Q.due_from(once, [], now: next_morning)
    twice = once + [ [ 1, true, next_morning + 9.hours ] ]
    assert_empty Q.due_from(twice, [], now: next_morning + 2.days)
    assert_equal [ 1 ], Q.due_from(twice, [], now: next_morning + 3.days)
    thrice = twice + [ [ 1, true, next_morning + 3.days + 9.hours ] ]
    assert_empty Q.due_from(thrice, [], now: next_morning + 30.days)
  end

  test "wrong again starts the cycle over; never-missed sentences never come back" do
    rows = [ [ 1, false, @now - 5.days ], [ 1, true, @now - 4.days ], [ 1, false, @now - 3.hours ], [ 2, true, @now - 3.hours ] ]
    assert_equal [ 1 ], Q.due_from(rows, [ @now - 2.hours, @now - 1.hour ], now: @now + 1.day)
  end

  test "the longest-waiting sentence comes first" do
    rows = [ [ 7, false, @now - 1.day ], [ 3, false, @now - 3.days ] ]
    assert_equal [ 3, 7 ], Q.due_from(rows, [ @now - 1.hour, @now - 2.hours ], now: @now)
  end
end

# Omakase: nothing on the exercise screen says that a sentence is a repetition.
class Learning::RetryQueueSilentTest < ActiveSupport::TestCase
  test "no repetition note exists in the exercise screen or the locales" do
    view = File.read(Rails.root.join("app/views/rounds/_exercise_body.html.erb"))
    refute_match(/again|noch einmal/i, view)
    refute I18n.exists?("ui.exercise.again", :de)
  end
end
