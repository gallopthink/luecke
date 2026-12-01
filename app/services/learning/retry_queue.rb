module Learning
  # A sentence the learner got wrong comes back, as it is (owner decision 2026-12-01: "we can allow ourselves to show some sentences
  # several times"). Everywhere else a sentence is never shown twice; this is the one exception.
  #
  #   wrong                      -> back after ROUNDS_LATER other completed rounds
  #   then right once            -> back once more CHECK_AFTER later (did it stick?)
  #   right twice after the miss -> done;  wrong again -> the cycle starts over
  #
  # At most PER_ROUND such sentences per round, at the positions in POSITIONS (never the first item, never two in a row).
  module RetryQueue
    PER_ROUND = 2
    POSITIONS = [ 3, 7 ].freeze
    ROUNDS_LATER = 2
    CHECK_AFTER = 1.day
    WINDOW = 30.days

    module_function

    # The exercise to serve at `position` of `session`, or nil.
    def due_exercise(user, session, position:, now: Time.current, excluded_ids: Set.new)
      return nil unless POSITIONS.include?(position)

      in_round = session.session_items.where.not(status: "replaced").pluck(:exercise_id)
      return nil if retries_in(user, session, in_round) >= PER_ROUND

      ids = due_ids(user, now: now) - in_round - excluded_ids.to_a
      return nil if ids.empty?

      Exercise.servable.where(id: ids).index_by(&:id).values_at(*ids).compact.first
    end

    # Ids of the exercises that are due again, the longest-waiting first.
    def due_ids(user, now: Time.current)
      rows = Attempt.where(user_id: user.id, counts_for_mastery: true).where("answered_at > ?", now - WINDOW)
                    .order(:answered_at, :id).pluck(:exercise_id, :correct, :answered_at)
      rounds = user.learning_sessions.where(status: "completed").where("completed_at > ?", now - WINDOW).pluck(:completed_at).sort
      due_from(rows, rounds, now: now)
    end

    # Pure: rows [[exercise_id, correct, answered_at], ...] in answer order, rounds = completion times of the learner's rounds.
    def due_from(rows, rounds, now:)
      due = []
      rows.group_by(&:first).each do |id, list|
        last_miss = list.rindex { |_, ok, _| !ok } or next
        after = list[(last_miss + 1)..]
        missed_at = list[last_miss][2]
        if after.empty?
          due << [ missed_at, id ] if rounds.count { |t| t > missed_at } >= ROUNDS_LATER
        elsif after.size == 1 && after[0][1]
          due << [ after[0][2], id ] if after[0][2] <= now - CHECK_AFTER
        end
      end
      due.sort.map(&:last)
    end

    # Items of this round whose sentence the learner had answered before the round began.
    def retries_in(user, session, ids)
      return 0 if ids.empty?

      Attempt.where(user_id: user.id, exercise_id: ids).where("answered_at < ?", session.created_at).distinct.count(:exercise_id)
    end

    # True when the learner answered this exercise before (the screen says "Diesen Satz hattest du falsch").
    def retry?(user, exercise_id, before:)
      Attempt.where(user_id: user.id, exercise_id: exercise_id, correct: false).where("answered_at < ?", before).exists?
    end
  end
end
