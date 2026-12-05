require "test_helper"

class WordMemoryTest < Minitest::Test
  W = Learning::WordMemory
  Stat = Struct.new(:attempts, :wrong, :streak, :streak_started_on, :last_correct_on, :ewma_error, :last_result, :due_at, :last_seen_at, keyword_init: true)
  DAY1 = Date.new(2026, 11, 1)
  T1 = Time.utc(2026, 11, 1, 9)

  def after(stat, correct, day_offset, hours: 0)
    attrs = W.update(stat, correct: correct, on: DAY1 + day_offset, at: T1 + day_offset * 86_400 + hours * 3600)
    Stat.new(**attrs.slice(:attempts, :wrong, :streak, :streak_started_on, :last_correct_on, :ewma_error, :last_result, :due_at, :last_seen_at))
  end

  def morning(day_offset) = (DAY1 + day_offset).in_time_zone.beginning_of_day

  def test_three_right_in_a_row_on_one_day_is_not_learned
    stat = nil
    3.times { stat = after(stat, true, 0) }
    assert_equal 1, stat.streak, "the streak counts days, not answers"
    assert_equal morning(1), stat.due_at, "right three times in one drill: back tomorrow, from the morning on"
    refute W.learned?(stat)
  end

  def test_after_a_miss_the_word_is_relearned_over_three_days
    stat = after(after(after(nil, true, 0), true, 1), true, 2) # learned
    stat = after(stat, false, 10)                                # forgotten
    stat = after(after(stat, true, 10), true, 10)                # retry + check in the same drill
    assert_equal T1 + 10 * 86_400 + 3 * 3600, stat.due_at, "a word just missed comes back once more the same day"
    stat = after(stat, true, 10, hours: 3)                       # that same-day look
    assert_equal morning(11), stat.due_at
    stat = after(stat, true, 11)
    refute W.learned?(stat)
    stat = after(stat, true, 13)
    assert W.learned?(stat)
  end

  def test_a_word_missed_again_and_again_gets_one_more_day_to_day_step
    stat = nil
    3.times { |d| stat = after(after(stat, false, d), true, d) }  # missed on three days
    stat = after(stat, true, 2, hours: 3)
    stat = after(stat, true, 3)
    assert_equal morning(4), stat.due_at, "missed 3 times: the next day again, not two days later"
    stat = after(stat, true, 4)
    assert_equal morning(6), stat.due_at
  end

  def test_three_right_in_a_row_over_two_days_is_learned_and_a_mistake_undoes_it
    stat = after(nil, true, 0)
    stat = after(stat, true, 1)
    stat = after(stat, true, 2)
    assert W.learned?(stat)
    stat = after(stat, false, 3)
    refute W.learned?(stat)
    assert_equal 0, stat.streak
  end

  def test_a_wrong_word_is_due_at_once_and_a_right_one_later
    assert_equal T1, after(nil, false, 0).due_at
    assert_operator after(nil, true, 0).due_at, :>, T1
  end

  def test_trip_ups_outrank_unseen_and_learned_words
    tripped = after(after(nil, true, 0), false, 0)
    learned = after(after(after(nil, true, 0), true, 1), true, 2)
    at = T1 + 2 * 86_400 + 60
    assert_operator W.priority(tripped, at), :>, W.priority(nil, at)
    assert_operator W.priority(nil, at), :>, W.priority(learned, at)
  end

  def test_tripping_compares_the_word_with_the_rule
    stat = nil
    [ false, true, false, false ].each { |ok| stat = after(stat, ok, 0) }
    assert W.tripping?(stat, rule_mean: 0.9)   # rule is fine, this word is not
    refute W.tripping?(stat, rule_mean: 0.2)   # the whole rule is weak: not about this word
    refute W.tripping?(after(nil, false, 0))   # too few answers
  end
end
