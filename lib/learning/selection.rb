module Learning
  # The pure heart of the selector: given a learner snapshot, a slot kind and a pool, return the next exercise.
  # No database, no clock (state.now), randomness only through the injected rng. Used by Learning::Selector (DB) and by
  # the simulation harness, so the tested code is the shipped code.
  module Selection
    FALLBACKS = {
      "trigger" => %i[trigger drill frontier review any],
      "drill" => %i[drill frontier review any],
      "frontier" => %i[frontier drill review any],
      "review" => %i[review drill frontier any],
      "consolidate" => %i[consolidate frontier drill any], # never review: with few secure rule-contexts it served the same one over and over
      "placement" => %i[placement frontier drill any]
    }.freeze
    MAX_TRIES = 10

    module_function

    # Plan for a new session: slot kinds plus the weak-at-start focus RCs (they share the guaranteed drill picks).
    def plan_session(state:, rng:, params: Params.default)
      if state.placement?(params)
        return { slots: Plan.build(counts_available: {}, placement: true, params: params, rng: rng), focus: [] }
      end

      avail = TargetPicker.availability(state, params)
      triggers = state.focus_triggers.empty? ? 0 : params.trigger.slots
      hard = params.challenge.enabled ? Challenge.hard_budget(state.results, params) : nil
      slots = Plan.build(counts_available: avail, params: params, rng: rng, triggers: triggers, hard: hard)
      { slots: slots, focus: focus_rcs(state, params) }
    end

    def focus_rcs(state, params)
      est = state.estimator(params)
      weak = state.states.keys.select do |c|
        state.catalog.key?(c) && TargetPicker.in_reach?(state.catalog[c], est, params) && est.effective(c, state.now) < Impact.mid_for(params.thresholds, state.catalog, c)
      end
      weak.sort_by { |c| [ -(1.0 - est.effective(c, state.now)) * Impact.for_code(state.catalog, c), c ] }.first(params.selector.focus_size)
    end

    # Returns a Pick or nil (pool exhausted for every candidate RC).
    def pick(state:, kind:, session:, pool:, rng:, params: Params.default, coverage: FrameCoverage.shipped, pinned: nil)
      kind = kind.to_s
      FALLBACKS.fetch(kind).each_with_index do |k, i|
        if k == :trigger
          found = TriggerPicker.pick(state: state, session: session, pool: pool, rng: rng, params: params)
          return found if found

          next
        end
        # `pinned` forces the first attempt onto one rule-context (replacement of a reported item); fallbacks follow as usual.
        targets = pinned && i.zero? ? [ pinned ] : TargetPicker.targets(k, state: state, session: session, rng: rng, params: params)
        unless (pinned && i.zero?) || k == :placement
          # variety inside the round (Learning::Mix): another kind than case/declension first when the round has had enough of it, from
          # what the other slot kinds offer if this one has none
          if i.zero? && k != :placement && Mix.wants_other?(session) && targets.first(3).all? { |c| Mix.family(c) == "decl" }
            others = %i[drill review frontier].flat_map { |kk| kk == k ? [] : TargetPicker.targets(kk, state: state, session: session, rng: rng, params: params) }
            targets = (others.reject { |c| Mix.family(c) == "decl" }.first(3) + targets).uniq
          end
          original = targets
          targets = Mix.order(targets, session)
          # the moved-back targets keep their chance: the tries cover the original first ones too
          targets = (targets.first(MAX_TRIES) + original.first(MAX_TRIES)).uniq
        end
        targets.first(MAX_TRIES * 2).each do |rc_code|
          choice = ExerciseChooser.choose(rc_code: rc_code, state: state, session: session, pool: pool, rng: rng,
                                          params: params, coverage: coverage)
          next unless choice

          fallback = choice.fallback || (k == :any ? :any : nil)
          # a consolidation is stored as a review (session_items.slot_kind knows drill / frontier / review / placement)
          served_kind = { any: "drill", consolidate: "review" }.fetch(k, k.to_s)
          return Pick.new(rc_code: rc_code, candidate: choice.candidate, slot_kind: served_kind, planned_kind: kind,
                          fallback: fallback, relaxed: choice.relaxed, cause: choice.cause)
        end
      end
      nil
    end

    # State after the learner was handed `pick` (served bookkeeping only; answers are applied by `apply_outcomes`).
    def record_served(state, pick)
      c = pick.candidate
      served = Served.new(exercise_id: c.id, rc_code: pick.rc_code, frame_id: c.frame_id, head_lemma: c.head_lemma, domain: c.domain,
                          register: c.register, tier: c.tier, slot_kind: pick.slot_kind, text_key: c.text_key, sentence_key: c.sentence_key, trigger_key: c.trigger_key)
      state.with(served_ids: state.served_ids | [ c.id ], recent_served: [ served ] + state.recent_served.first(2_000))
    end

    # Applies per-RC outcomes (Attribution::Outcome or {rc_code:, correct:, weight:}) at time `at`.
    def apply_outcomes(state, outcomes, at:, params: Params.default)
      states = state.states.dup
      outcomes.each do |o|
        code, ok, weight = o.respond_to?(:rc_code) ? [ o.rc_code, o.correct, o.weight ] : o.values_at(:rc_code, :correct, :weight)
        states[code] = Mastery.update(states[code], correct: ok, weight: weight || 1.0, at: at, params: params)
      end
      all_ok = outcomes.all? { |o| o.respond_to?(:correct) ? o.correct : o[:correct] }
      next_state = state.with(states: states, attempts_count: state.attempts_count + 1, results: (state.results + [ all_ok ]).last(60), now: at)
      level = next_state.estimator(params).level_estimate(at, attempts: next_state.attempts_count).level
      next_state.with(level: level)
    end
  end
end
