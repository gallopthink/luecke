module Learning
  # Decides whether the next press on "Üben" opens a word drill instead of a normal round. Returns ["mixed", reason] or nil; the kinds below
  # that are due go into that one drill together.
  #   kind "ndecl"   reason :mistakes  at least MISTAKES new n-Deklination mistakes (typed answers) since the last n-Deklination drill
  #                  reason :review    drilled words are due again (REVIEW_DUE of them), a day or more after that drill
  #   kind "gender"  reason :mistakes  at least GENDER_WORDS different nouns whose gender was missed since the last gender drill
  #   kind "plural"  reason :mistakes  at least PLURAL_WORDS different nouns whose plural was missed in the sentences since the last one
  #   kind "verb" / "prep"  reason :mistakes  at least CASE_WORDS different verbs / prepositions answered wrong since the last drill of that kind
  # At least ROUNDS_BETWEEN normal rounds are completed after any drill: the sentence rounds are the main practice (they space the
  # repetitions themselves), a word drill is an occasional extra (with steady mistakes: three rounds, a drill, three rounds, ...).
  # When both kinds are due, the one that had its drill longest ago (or never) comes first.
  module WordDrillTrigger
    MISTAKES = 2
    GENDER_WORDS = 2
    PLURAL_WORDS = 2
    CASE_WORDS = 2
    WINDOW_DAYS = 30
    ROUNDS_BETWEEN = 3
    REVIEW_DUE = 5

    module_function

    # [kind, reason] or nil. The kinds that are due are practised together in ONE mixed drill (WordDrillPlay.start_mixed).
    def call(user, at: Time.current)
      last_any = user.word_drills.completed.maximum(:completed_at)
      return nil if last_any && user.learning_sessions.completed.where("completed_at > ?", last_any).count < ROUNDS_BETWEEN

      due = due_kinds(user, at: at)
      due.empty? ? nil : [ WordDrillPlay::MIXED, due.first[1] ]
    end

    # [[kind, reason, last drill of that kind], ...], the longest-undrilled kind first. A mixed drill counts as a drill of every kind.
    def due_kinds(user, at: Time.current)
      last = ->(kind) { user.word_drills.completed.where(kind: [ kind, WordDrillPlay::MIXED ]).maximum(:completed_at) }
      due = []
      last_ndecl = last.call("ndecl")
      reason = ndecl_reason(user, last_ndecl, at)
      due << [ "ndecl", reason, last_ndecl ] if reason
      last_gender = last.call("gender")
      due << [ "gender", :mistakes, last_gender ] if gender_misses(user, last_gender, at) >= GENDER_WORDS
      last_plural = last.call("plural")
      due << [ "plural", :mistakes, last_plural ] if plural_misses(user, last_plural, at) >= PLURAL_WORDS
      %w[verb prep].each do |kind|
        l = last.call(kind)
        due << [ kind, :mistakes, l ] if case_misses(user, kind, l, at) >= CASE_WORDS
      end
      due.sort_by { |_, _, l| l ? l.to_f : -1.0 }
    end

    def ndecl_reason(user, last, at)
      return :mistakes if mistakes_since(user, last, at) >= MISTAKES
      return :review if last && last < at - 1.day && due_words(user, at) >= REVIEW_DUE

      nil
    end

    def mistakes_since(user, last, at)
      since = [ last, at - WINDOW_DAYS.days ].compact.max
      AttemptRuleContext
        .joins("INNER JOIN attempts ON attempts.id = attempt_rule_contexts.attempt_id " \
               "INNER JOIN rule_contexts ON rule_contexts.id = attempt_rule_contexts.rule_context_id")
        .where(attempts: { user_id: user.id }, correct: false)
        .where("rule_contexts.code LIKE 'NOUN.NDECL.%'")
        .where("attempts.answered_at > ?", since)
        .count
    end

    # Nouns whose last plural answer was wrong and happened after the last drill with plural cards.
    def plural_misses(user, last, at)
      WordTracker.backfill_plural!(user)
      since = [ last, at - WINDOW_DAYS.days ].compact.max
      WordStat.where(user_id: user.id, kind: "plural", last_result: false).where("last_seen_at > ?", since).count
    end

    # Nouns whose last gender answer was wrong and happened after the last gender drill.
    def gender_misses(user, last, at)
      since = [ last, at - WINDOW_DAYS.days ].compact.max
      WordStat.where(user_id: user.id, kind: "gender", last_result: false).where("last_seen_at > ?", since).count
    end

    # Different verbs / prepositions (trigger "verb:helfen") answered wrong since the last drill of that kind.
    def case_misses(user, kind, last, at)
      since = [ last, at - WINDOW_DAYS.days ].compact.max
      Attempt.joins(:exercise)
             .where(user_id: user.id, correct: false, counts_for_mastery: true)
             .where("exercises.trigger_key LIKE ?", "#{kind}:%")
             .where("attempts.answered_at > ?", since)
             .distinct.count("exercises.trigger_key")
    end

    # Drilled words that are not learned yet and are due again.
    def due_words(user, at)
      stats = WordTracker.stats_for(user)
      NDeclWords.all.count { |w| s = stats[w.lemma]; WordMemory.seen?(s) && !WordMemory.learned?(s) && WordMemory.due?(s, at) }
    end
  end
end
