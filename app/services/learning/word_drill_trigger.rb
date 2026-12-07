module Learning
  # Decides whether the next press on "Üben" opens a word drill (the multiple-choice cards) instead of a normal round. Returns
  # ["mixed", reason] or nil; every kind that is due goes into that one drill.
  #
  # Two reasons, for every kind (ndecl, gender, plural, verb, prep):
  #   :mistakes  new mistakes on words of that kind since its last drill (see the thresholds below)
  #   :review    REVIEW_DUE words of that kind the learner has got WRONG before are due again by their spacing (WordMemory: a miss is due
  #              at once, then 1, 2, 4, 8 … days after each right answer), learned ones included (owner, 2026-12-02: "it needs to remember
  #              more of what I forgot"). Words only ever answered right are never reviewed here (2026-12-03: "plenty are easy").
  # Up to MAX_IN_A_ROW drills in a row when there is still something due (owner, 2026-12-02), then a normal round comes first.
  # When several kinds are due, the one that had its drill longest ago (or never) comes first.
  module WordDrillTrigger
    MISTAKES = 2
    GENDER_WORDS = 1
    PLURAL_WORDS = 2
    CASE_WORDS = 2
    WINDOW_DAYS = 30
    MAX_IN_A_ROW = 3
    REVIEW_DUE = 3

    module_function

    # [kind, reason] or nil. The kinds that are due are practised together in ONE mixed drill (WordDrillPlay.start_mixed).
    def call(user, at: Time.current)
      # a verb or preposition about to be brought in by the sentences is met in the drill first (owner, 2026-12-03)
      return [ WordDrillPlay::MIXED, :intro ] if intro_words(user, at).any?

      last_round = user.learning_sessions.completed.maximum(:completed_at)
      drills = user.word_drills.completed.where("word_drills.reason IS NULL OR word_drills.reason <> ?", GenderProbe::REASON) # a probe between sentences is not a drill between rounds
      in_a_row = last_round ? drills.where("completed_at > ?", last_round).count : drills.count
      return nil if in_a_row >= MAX_IN_A_ROW

      due = due_kinds(user, at: at)
      due.empty? ? nil : [ WordDrillPlay::MIXED, due.first[1] ]
    end

    # [[kind, reason, last drill of that kind], ...], the longest-undrilled kind first. A mixed drill counts as a drill of every kind.
    def due_kinds(user, at: Time.current)
      last = ->(kind) { user.word_drills.completed.where("word_drills.reason IS NULL OR word_drills.reason <> ?", GenderProbe::REASON).where(kind: [ kind, WordDrillPlay::MIXED ]).maximum(:completed_at) }
      due = []
      last_ndecl = last.call("ndecl")
      reason = ndecl_reason(user, last_ndecl, at)
      due << [ "ndecl", reason, last_ndecl ] if reason
      last_gender = last.call("gender")
      reason = gender_reason(user, last_gender, at)
      due << [ "gender", reason, last_gender ] if reason
      last_plural = last.call("plural")
      reason = if plural_misses(user, last_plural, at) >= PLURAL_WORDS then :mistakes
               elsif review_due(user, "plural", at) >= REVIEW_DUE then :review
               end
      due << [ "plural", reason, last_plural ] if reason
      %w[verb prep].each do |kind|
        l = last.call(kind)
        reason = if case_misses(user, kind, l, at) >= CASE_WORDS then :mistakes
                 elsif review_due(user, kind, at) >= REVIEW_DUE then :review
                 end
        due << [ kind, reason, l ] if reason
      end
      l = last.call("adj")
      WordTracker.backfill_adj!(user)
      reason = if adj_misses(user, l) >= 1 then :mistakes
               elsif review_due(user, "adj", at) >= REVIEW_DUE then :review
               end
      due << [ "adj", reason, l ] if reason
      due.sort_by { |_, _, l| l ? l.to_f : -1.0 }
    end

    def ndecl_reason(user, last, at)
      return :mistakes if mistakes_since(user, last, at) >= MISTAKES
      return :review if due_words(user, at) >= REVIEW_DUE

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

    def gender_reason(user, last, at)
      WordTracker.backfill_gender!(user)
      return :mistakes if gender_misses(user, last, at) >= GENDER_WORDS
      return :review if review_due(user, "gender", at) >= REVIEW_DUE

      nil
    end

    # Sentences whose adjective ending was missed since the last drill that had adjective cards.
    def adj_misses(user, last)
      scope = WordStat.where(user_id: user.id, kind: "adj", last_result: false)
      scope = scope.where("last_seen_at > ?", last) if last
      scope.count
    end

    INTRO_MAX = 3

    # Focus words (Learning::TriggerFocus: the verbs and prepositions the sentences are about to practise) the learner has neither met in a
    # sentence nor in the drill, and for which the drill has a card: they are introduced with multiple-choice cards before the round.
    # ["prep", "gegenüber"], ...
    def intro_words(user, at)
      focus = StateLoader.focus_triggers(user, at, Config.params)
      return [] if focus.empty?

      met = StateLoader.trigger_stats(user).keys
      drilled = WordStat.where(user_id: user.id, kind: %w[verb prep]).pluck(:kind, :lemma).map { |k, l| "#{k}:#{l}" }
      (focus - met - drilled).filter_map do |key|
        kind, id = key.split(":", 2)
        lemma = id.tr("_", " ")
        [ kind, lemma ] if CaseWords.find(kind, lemma)
      end.first(INTRO_MAX)
    rescue StandardError
      []
    end

    # Words of a kind the learner has got wrong at least once whose spacing says: ask again now (WordDrillPlay.needed?).
    def review_due(user, kind, at)
      WordStat.where(user_id: user.id, kind: kind).where("wrong > 0").count { |st| WordDrillPlay.needed?(st, at) }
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
             .pluck("exercises.trigger_key", :diagnosis, "exercises.token_info", :raw_answer)
             .select do |_, diagnosis, info, raw| # Learning::CaseSlip
               CaseSlip.case_error?(diagnosis, info.is_a?(String) ? JSON.parse(info) : info, raw_answer: raw, inflector: Grammar::Registry.current.inflector)
             end
             .map(&:first).uniq.size
    end

    # n-Deklination words met before that are due again (learned or not).
    def due_words(user, at)
      stats = WordTracker.stats_for(user)
      NDeclWords.all.count { |w| WordDrillPlay.needed?(stats[w.lemma], at) }
    end
  end
end
