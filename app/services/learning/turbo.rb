module Learning
  # Turbo: a rule that does not get in (practised often, still weak) gets a whole round of its own, every sentence on that one rule
  # (owner, 2026-12-07: "if something is not getting in we drill it aggressively"). The app decides, like every round: no button.
  #
  #   stuck      in reach of the learner's level, at least MIN_ATTEMPTS answers, effective mastery under BELOW
  #   when       at most one turbo round in every ROUNDS_BETWEEN + 1 rounds, the same rule at most once in COOLDOWN_HOURS
  #   supply     at least MIN_SUPPLY active sentences of the rule, or the round would loop
  #   the round  every slot pinned to the rule, every third one to its look-alike (contrast below) (Selection falls back to its neighbours only when nothing is left); the exercise page and
  #              the recap show the turbo look (rounds/_turbo_banner)
  module Turbo
    MIN_ATTEMPTS = 12
    BELOW = 0.35
    ROUNDS_BETWEEN = 2
    COOLDOWN_HOURS = 20
    MIN_SUPPLY = 8
    SECONDS = 25 # the countdown per sentence on the turbo banner (turbo_timer_controller.js)

    module_function

    # The rule-context code for a turbo round now, or nil.
    def pick(user, state, params, now: Time.current)
      return nil if state.placement?(params)

      recent = user.learning_sessions.where(status: %w[completed in_progress abandoned]).order(started_at: :desc).limit(ROUNDS_BETWEEN).pluck(:plan)
      return nil if recent.any? { |p| p.is_a?(Hash) && p["turbo"] }

      cooled = user.learning_sessions.where("started_at > ?", now - COOLDOWN_HOURS * 3600).pluck(:plan)
                   .filter_map { |p| p["turbo"] if p.is_a?(Hash) }.to_set
      est = state.estimator(params)
      stuck = state.states.filter_map do |code, st|
        info = state.catalog[code] or next
        next if st.n < MIN_ATTEMPTS || cooled.include?(code) || !TargetPicker.in_reach?(info, est, params)

        eff = est.effective(code, state.now)
        [ code, eff ] if eff < BELOW
      end
      stuck.sort_by(&:last).map(&:first).find { |code| supply(code) >= MIN_SUPPLY }
    end

    # A turbo round is not ten sentences of one answer: "Sie" ten times in a row is answered by reflex, not by telling the cases apart
    # (owner, 2026-12-13: "there was not a single Ihnen in the whole turbo round, those were 100% Akkusativ"). Every third sentence is the
    # rule it gets confused with: the same form class in another case (PRON.PERS.AKK.FORMAL <-> PRON.PERS.DAT.FORMAL), else the other
    # article type (ADJ.GEN.N.STRONG <-> ADJ.GEN.N.WEAK). Interleaving confusable categories beats blocked practice (Rohrer & Taylor 2007;
    # Brunmair & Richter 2019, meta-analysis).
    CASES = %w[AKK DAT NOM GEN].freeze
    DECLS = { "STRONG" => %w[WEAK MIXED], "WEAK" => %w[STRONG MIXED], "MIXED" => %w[WEAK STRONG] }.freeze
    CONTRAST_EVERY = 3

    def contrast(code)
      parts = code.to_s.split(".")
      candidates = []
      if (i = parts.index { |p| CASES.include?(p) })
        (CASES - [ parts[i] ]).each { |c| candidates << parts.dup.tap { |x| x[i] = c }.join(".") }
      end
      if (j = parts.index { |p| DECLS.key?(p) })
        DECLS[parts[j]].each { |d| candidates << parts.dup.tap { |x| x[j] = d }.join(".") }
      end
      candidates.find { |c| supply(c) >= MIN_SUPPLY / 2 }
    end

    def target_for(code, contrast_code, position)
      return code if code.nil? || contrast_code.nil?

      (position % CONTRAST_EVERY).zero? ? contrast_code : code
    end

    # A turbo round on the words the learner gets wrong in that rule (owner, 2026-12-19: "this was based on a generic rule, Dativ vs
    # Akkusativ verbs, but it should focus on the specific verbs I get wrong … didn't feel productive": the round on "dir/dich" served
    # sich gönnen, sich leisten … while the misses were sich ansehen 0 of 4, sich überlegen 0 of 3, sich kaufen 1 of 4).
    # The words (trigger verbs, prepositions, constructions) of this rule-context with more misses than right answers, most misses
    # first; each at most WORD_REPEAT times a round, a sentence not answered before preferred (the rule, not the memory of one sentence).
    # nil when no such word has a sentence left: the usual selection fills the slot.
    def missed_words(user, code)
      rows = ::Attempt.joins(:exercise, attempt_rule_contexts: :rule_context)
                      .where(user_id: user.id, rule_contexts: { code: code }).where.not(exercises: { trigger_key: [ nil, "" ] })
                      .group("exercises.trigger_key", "attempt_rule_contexts.correct").count
      net = Hash.new(0)
      rows.each { |(key, ok), n| net[key] += ok ? -n : n }
      net.select { |_, v| v.positive? }.sort_by { |k, v| [ -v, k ] }.map(&:first)
    end

    # One word at a time (owner, 2026-12-19: "three very similar sentences with three different verbs, how am I supposed to learn from
    # that? I don't even remember which one I got wrong"): the most-missed word stays until it was answered right in this round, up to
    # WORD_REPEAT times; first the very sentence the learner got wrong with it, then other sentences of the same word. Only then the
    # next word.
    WORD_REPEAT = 3

    def missed_word_exercise(user, session, code)
      rc = ::RuleContext.find_by(code: code) or return nil
      words = missed_words(user, code)
      return nil if words.empty?

      items = session.session_items.includes(:exercise, :attempt).to_a
      served = items.map(&:exercise)
      done = items.select { |i| i.attempt&.correct }.map { |i| i.exercise.trigger_key }.to_set
      used = served.map(&:trigger_key).tally
      # the very sentence missed, but only from the next day on (the same day its answer is just remembered)
      wrong_ids = ::Attempt.joins(:exercise).where(user_id: user.id, correct: false, exercises: { primary_rule_context_id: rc.id })
                           .where("attempts.answered_at < ?", Time.current.beginning_of_day).order(answered_at: :desc).pluck(:exercise_id)
      today = ::Attempt.where(user_id: user.id).where("answered_at >= ?", Time.current.beginning_of_day).select(:exercise_id)
      answered = ::Attempt.where(user_id: user.id).select(:exercise_id)
      words.each do |word|
        next if done.include?(word) || used[word].to_i >= WORD_REPEAT

        scope = ::Exercise.where(status: "active", primary_rule_context_id: rc.id, trigger_key: word).where.not(id: served.map(&:id)).where.not(id: today)
        ex = scope.where(id: wrong_ids).first || scope.where.not(id: answered).order(Arel.sql("RANDOM()")).first ||
             scope.order(Arel.sql("RANDOM()")).first
        return ex if ex
      end
      nil
    end

    def supply(code)
      rc = ::RuleContext.find_by(code: code) or return 0
      ::Exercise.where(status: "active", primary_rule_context_id: rc.id).count
    end

    def title(code) = CatalogCache.fetch[code]&.title || code
  end
end
