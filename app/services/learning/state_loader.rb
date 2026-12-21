module Learning
  # Builds the immutable LearnerState (what the pure selector sees) from the database: masteries, served history, hidden
  # exercises and the answer history needed while the learner is still in placement. ~5 indexed queries.
  module StateLoader
    module_function

    def call(user, now: Time.current, params: Config.params, catalog: CatalogCache.fetch)
      LearnerState.new(
        catalog: catalog,
        states: MasteryStore.load(user),
        level: user.level_estimate,
        attempts_count: user.attempts_count,
        results: results_for(user, params),
        served_ids: served_ids(user),
        recent_served: recent_served(user, params),
        excluded_ids: Exclusions.exercise_ids_for(user).to_set,
        now: now,
        focus_triggers: focus_triggers(user, now, params),
        due_words: due_words(user, now)
      )
    end

    # Words missed or due in the word memory (gender, plural, n-Deklination, verbs, prepositions): nouns by lemma, verbs and prepositions
    # as their trigger key ("verb:helfen"). Learning::ExerciseChooser prefers sentences with them.
    DUE_KINDS = { "gender" => nil, "plural" => nil, "word" => nil, "verb" => "verb", "prep" => "prep" }.freeze

    def due_words(user, now)
      WordStat.where(user_id: user.id, kind: DUE_KINDS.keys).where("wrong > 0").where("last_result = ? OR due_at <= ?", false, now)
              .limit(400).pluck(:kind, :lemma).map { |k, l| DUE_KINDS[k] ? "#{DUE_KINDS[k]}:#{l}" : l }.to_set
    rescue StandardError
      Set.new
    end

    # Exercises the learner has seen, newest first and capped: the "never served" rule only needs the history that can still
    # matter (a heavy user has thousands of rows; the oldest ones are treated as unseen again once the pool runs dry).
    SERVED_IDS_CAP = 5_000

    def served_ids(user)
      SessionItem.where(user_id: user.id).order(id: :desc).limit(SERVED_IDS_CAP).pluck(:exercise_id).to_set
    end

    # Newest first. `rule_context` is the slot's target RC; the exercise supplies frame, lemma, domain, register.
    def recent_served(user, params)
      SessionItem.where(user_id: user.id).joins(:exercise, :rule_context)
                 .order(served_at: :desc, id: :desc).limit(params.selector.history_limit)
                 .pluck(:exercise_id, "rule_contexts.code", "exercises.frame_id", "exercises.head_lemma", "exercises.domain",
                        "exercises.register", "exercises.tier", :slot_kind, "exercises.sentence_before", "exercises.sentence_after", "exercises.sentence_key", "exercises.trigger_key")
                 .map { |id, code, frame, lemma, domain, register, tier, kind, before, after, key, trigger| Served.new(exercise_id: id, rc_code: code, frame_id: frame, head_lemma: lemma, domain: domain, register: register, tier: tier, slot_kind: kind, text_key: TextKey.call(before, after), sentence_key: key, trigger_key: trigger) }
    end

    TRIGGER_LIKE = "exercises.trigger_key LIKE 'verb:%' OR exercises.trigger_key LIKE 'prep:%'".freeze
    CEFR = %w[A1 A2 B1 B2 C1 C2].freeze
    COUNTS = Concurrent::Map.new

    # The verbs / prepositions the learner is learning right now (Learning::TriggerFocus). Derived from the attempts every time, so there is no
    # stored state that could drift; a stale or missing value cannot happen.
    def focus_triggers(user, now, params)
      return [] unless params.trigger.slots.positive?
      return [] if user.attempts_count < params.placement_target

      TriggerFocus.call(stats: trigger_stats(user), counts: unseen_trigger_counts(user), now: now, params: params, seed: user.public_id.to_s)
    end

    # Servable exercises per trigger that this learner has NOT had yet: a word with only a few sentences left stops being a focus word,
    # instead of being drilled with the same sentences again and again.
    def unseen_trigger_counts(user)
      served = SessionItem.where(user_id: user.id).joins(:exercise).where(TRIGGER_LIKE).group("exercises.trigger_key").distinct.count("session_items.exercise_id")
      trigger_counts(user.level_estimate).to_h { |key, total| [ key, [ total - served.fetch(key, 0), 0 ].max ] }
    end

    # A right answer that is also right in another case ("gegenüber der Kollegin": Dativ and Genitiv look the same) proves nothing about the
    # trigger: it counts half and breaks a "learned" streak, so the word stays in focus and comes back within the next rounds.
    def trigger_stats(user)
      stats = {}
      inflector = Grammar::Registry.current.inflector
      ambiguous = Hash.new { |h, (id, gap)| h[[ id, gap ]] = Content::CaseEvidence.ambiguous?(gap, inflector) }
      Attempt.where(user_id: user.id, counts_for_mastery: true).joins(:exercise).where(TRIGGER_LIKE).order(answered_at: :desc, id: :desc).limit(3_000)
             .pluck("exercises.trigger_key", :correct, :answered_at, "exercises.id", "exercises.gap", :diagnosis, "exercises.token_info", :raw_answer)
             .each do |key, correct, at, ex_id, gap, diagnosis, token_info, raw|
        # a wrong answer whose case was right (plural, gender, an ending) says nothing about the verb / preposition (Learning::CaseSlip)
        next if !correct && !CaseSlip.case_error?(diagnosis, token_info.is_a?(String) ? JSON.parse(token_info) : token_info,
                                                  raw_answer: raw, inflector: Grammar::Registry.current.inflector)

        s = (stats[key] ||= { n: 0, correct: 0, last_at: at, recent: [] })
        gap = JSON.parse(gap) if gap.is_a?(String)
        weak = correct && ambiguous[[ ex_id, gap ]]
        s[:n] += 1
        s[:correct] += weak ? 0.5 : (correct ? 1 : 0)
        s[:recent] << (weak ? nil : correct)
      end
      stats
    end

    # Servable exercises per trigger up to the learner's level (10 minutes cache per process).
    def trigger_counts(level)
      allowed = CEFR.first((CEFR.index(level.to_s) || 0) + 1)
      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      hit = COUNTS[allowed]
      return hit[1] if hit && now - hit[0] < 600 && !Rails.env.test?

      counts = Exercise.servable.where(cefr: allowed).where(TRIGGER_LIKE).group(:trigger_key).count
      COUNTS[allowed] = [ now, counts ]
      counts
    end

    # Chronological correctness of the learner's attempts: all of them during placement, afterwards the last ones the challenge
    # controller looks at (Learning::Challenge, its accuracy window).
    def results_for(user, params)
      scope = Attempt.where(user_id: user.id)
      return scope.order(:answered_at, :id).pluck(:correct) if user.attempts_count < params.placement_target

      scope.order(answered_at: :desc, id: :desc).limit(params.challenge.window).pluck(:correct).reverse
    end
  end
end
