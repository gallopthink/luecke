module Learning
  # What the app remembers about one learner and one WORD (not a rule): how often they got it right in a row, how often they trip on it and
  # when it is due again. Pure rules; the persistence is Learning::WordTracker. A `stat` is any object that answers attempts, wrong,
  # streak, streak_started_on, last_correct_on, ewma_error and due_at (a WordStat row), or nil for a word never seen.
  module WordMemory
    LEARNED_STREAK = 3       # days in a row with a right answer (and no miss in between) ...
    ALPHA = 0.35             # weight of the newest answer in the error average
    PRIOR_ERROR = 0.3        # error average of a word never seen
    INTERVAL_DAYS = [ 0, 1, 2, 4, 8, 16, 32 ].freeze # next review after a streak of n right answers
    TRIP_MIN_ATTEMPTS = 3
    TRIP_ERROR = 0.45
    TRIP_GAP = 0.3

    module_function

    def seen?(stat) = !stat.nil? && stat.attempts.to_i.positive?

    # Learned = LEARNED_STREAK right in a row AND they did not all happen on one day (a word is not "known" because of one lucky minute).
    # One mistake ends the streak, so a learned word that is forgotten has to be learned again.
    def learned?(stat)
      return false unless stat && stat.streak.to_i >= LEARNED_STREAK && stat.streak_started_on && stat.last_correct_on

      stat.last_correct_on > stat.streak_started_on
    end

    def due?(stat, at) = stat.nil? || stat.due_at.nil? || stat.due_at <= at

    # The new column values after one answer. `on` is the day of the answer, `at` the moment.
    def update(stat, correct:, on:, at:)
      attempts = stat&.attempts.to_i + 1
      wrong = stat&.wrong.to_i + (correct ? 0 : 1)
      previous = stat ? stat.ewma_error.to_f : PRIOR_ERROR
      ewma = ALPHA * (correct ? 0.0 : 1.0) + (1 - ALPHA) * previous
      if correct
        # The streak counts DAYS of success, not answers: right three times in one drill (miss, retry, check) is one day, "come back
        # tomorrow", not "learned, in four days". Learned = right on three separate days in a row (successive relearning).
        same_day = stat && stat.streak.to_i >= 1 && stat.last_correct_on == on
        streak = same_day ? stat.streak.to_i : stat&.streak.to_i + 1
        started = streak == 1 ? (same_day ? stat.streak_started_on || on : on) : (stat&.streak_started_on || on)
        due = at + INTERVAL_DAYS[[ streak, INTERVAL_DAYS.size - 1 ].min].days
        { attempts: attempts, wrong: wrong, streak: streak, streak_started_on: started, last_correct_on: on, ewma_error: ewma, last_result: true,
          last_seen_at: at, due_at: due }
      else
        { attempts: attempts, wrong: wrong, streak: 0, streak_started_on: nil, last_correct_on: stat&.last_correct_on, ewma_error: ewma,
          last_result: false, last_seen_at: at, due_at: at }
      end
    end

    # Higher = ask sooner: words they trip on, words that are due, words never seen; learned words that are not due drop to the bottom.
    def priority(stat, at)
      return 1.2 unless seen?(stat)

      score = 2.0 * stat.ewma_error.to_f
      score += due?(stat, at) ? 0.8 : -0.6
      score -= 1.5 if learned?(stat) && !due?(stat, at)
      score += 0.5 if stat.last_result == false
      score
    end

    # A word they get wrong far more often than their grasp of the rule explains ("cases and gender are fine, but never this word").
    # `rule_mean` is the learner's mean mastery (0..1) of the rule-contexts involved, nil when unknown.
    def tripping?(stat, rule_mean: nil)
      return false unless stat && stat.attempts.to_i >= TRIP_MIN_ATTEMPTS && stat.ewma_error.to_f >= TRIP_ERROR

      rule_mean.nil? || stat.ewma_error.to_f - (1.0 - rule_mean) >= TRIP_GAP
    end
  end
end
