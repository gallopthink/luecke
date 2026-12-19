module Learning
  # What the app remembers about one learner and one WORD (not a rule): how often they got it right in a row, how often they trip on it and
  # when it is due again. Pure rules; the persistence is Learning::WordTracker. A `stat` is any object that answers attempts, wrong,
  # streak, streak_started_on, last_correct_on, ewma_error and due_at (a WordStat row), or nil for a word never seen.
  module WordMemory
    LEARNED_STREAK = 3       # days in a row with a right answer (and no miss in between) ...
    ALPHA = 0.35             # weight of the newest answer in the error average
    PRIOR_ERROR = 0.3        # error average of a word never seen
    INTERVAL_DAYS = [ 0, 1, 2, 4, 8, 16, 32 ].freeze # next review after a streak of n right answers
    HARD_INTERVAL_DAYS = [ 0, 1, 1, 2, 4, 8, 16, 32 ].freeze # the same for a word missed HARD_WRONG times or more: one more day-to-day step
    HARD_WRONG = 3
    SAME_DAY_HOURS = 3       # a word just missed and then got right comes back once more the same day, this many hours later
    SAME_DAY_MIN_GAP = 2 * 3600 # a right answer this long after the previous one is that same-day look (not the retry in the same drill)
    # A word missed and then relearned inside a quiz (its repeat answered right) waits this long before another quiz asks it again
    # (owner, 2026-12-19: "die Gärten … repeated in too short interval": missed at 19:46, it was in the next two quizzes, 8 and 1 minute
    # later). Successive relearning: practise until right once, then relearn in a LATER, spaced session; extra right answers in the
    # same sitting add little once spaced relearning follows (Rawson & Dunlosky 2011; Rawson, Vaughn & Dunlosky 2016). The absolute
    # spacing between retrievals is what drives long-term retention (Karpicke & Bauernschmidt 2011). The 3 hours are the existing
    # same-day look; after that the day ladder below (optimal gap ≈ 20-40 % of a one-week retention interval: 1-3 days, Cepeda et al. 2008).
    RELEARNED_HOLD_HOURS = SAME_DAY_HOURS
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
    def update(stat, correct:, on:, at:, kind: nil)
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
        due = next_due(stat, streak, same_day, wrong, on, at, kind: kind)
        { attempts: attempts, wrong: wrong, streak: streak, streak_started_on: started, last_correct_on: on, ewma_error: ewma, last_result: true,
          last_seen_at: at, due_at: due }
      else
        { attempts: attempts, wrong: wrong, streak: 0, streak_started_on: nil, last_correct_on: stat&.last_correct_on, ewma_error: ewma,
          last_result: false, last_seen_at: at, due_at: at }
      end
    end

    # When a word that was right comes back (owner, 2026-12-05: "this feels too spaced out … I already need reinforcement"):
    #   - a word with misses, right again for the first time today: back the same day, SAME_DAY_HOURS later (one more look before sleep;
    #     the retry and the check card of the drill are minutes apart and do not count as that look)
    #   - after that look, or for a word never missed: at the START of the day of its next review (a miss at 13:30 is back the next
    #     morning, not after 13:30), with HARD_INTERVAL_DAYS for words missed HARD_WRONG times or more
    #   - a looked-up word (vocab) has no same-day look: the click that saved it is a look-up, not a failed recall, and one word on its
    #     own is easy to hold for a few hours, so the hours-later card proves nothing (owner, 2026-12-19: "I know imponieren now, you
    #     should better space the repetition, especially when there is no other vocabulary"); it comes back the next day, then 2, 4 ...
    def next_due(stat, streak, same_day, wrong, on, at, kind: nil)
      table = wrong >= HARD_WRONG ? HARD_INTERVAL_DAYS : INTERVAL_DAYS
      days = table[[ streak, table.size - 1 ].min]
      next_day = days.zero? ? at : (on + days).in_time_zone.beginning_of_day
      return next_day unless streak == 1 && wrong.positive? && kind != "vocab"

      last = stat.respond_to?(:last_seen_at) ? stat.last_seen_at : nil
      if !same_day then [ at + SAME_DAY_HOURS * 3600, next_day ].min
      elsif last && at - last >= SAME_DAY_MIN_GAP then next_day                       # this was the same-day look
      else [ stat.due_at || (at + SAME_DAY_HOURS * 3600), next_day ].min             # the check card minutes later keeps the look
      end
    end

    # The due time after a miss was relearned in the same quiz: the next look waits RELEARNED_HOLD_HOURS. The miss itself stays recorded
    # (streak 0, last_result false): only a right FIRST try in that later quiz counts as recalled ("das Limit", owner 2026-12-13).
    def relearned_due(stat, at)
      hold = at + RELEARNED_HOLD_HOURS * 3600
      stat&.due_at && stat.due_at > hold ? stat.due_at : hold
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
