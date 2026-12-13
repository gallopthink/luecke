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

    def supply(code)
      rc = ::RuleContext.find_by(code: code) or return 0
      ::Exercise.where(status: "active", primary_rule_context_id: rc.id).count
    end

    def title(code) = CatalogCache.fetch[code]&.title || code
  end
end
