module Learning
  # Chooses which rule-context a slot targets (docs/02-architecture.md 6.3 "Target RC per slot"). Every method returns
  # an ordered Array of RC codes: the first is the preferred target, the rest are fallbacks in rank order, so the caller
  # can walk down the list when an RC has no servable supply.
  module TargetPicker
    module_function

    # Counts of RCs that could serve each kind right now; input of Plan.build.
    def availability(state, params)
      est = state.estimator(params)
      {
        drill: drill_eligible(est, state, params, focus: []).size,
        consolidate: state.states.keys.count { |c| state.catalog.key?(c) && Challenge.consolidating?(est.effective(c, state.now), params) },
        frontier: frontier_candidates(est, state, params).size,
        review: secure_codes(est, state).size
      }
    end

    def targets(kind, state:, session:, rng:, params:)
      est = state.estimator(params)
      case kind.to_sym
      when :placement then placement(est, state, session, params)
      when :drill then drill(est, state, session, rng, params)
      when :frontier then frontier_candidates(est, state, params)
      when :review then review(est, state, session)
      when :consolidate then consolidate(est, state, session, params)
      when :any then any(est, state, params)
      else raise ArgumentError, "unknown slot kind #{kind.inspect}"
      end
    end

    # --- drill ---------------------------------------------------------------------------------------------------

    # RCs worth drilling: practised, not yet secure, and either not yet good (effective mastery below `mid`, so an RC that
    # was weak keeps being drilled while it climbs out of the weak band, also in back-to-back sessions where nothing
    # becomes due: D-3) or due (spaced repetition). `focus` RCs (weak when the session started) stay eligible for the
    # whole session.
    def drill_eligible(est, state, params, focus:)
      th = params.thresholds
      state.states.keys.select do |code|
        next false unless state.catalog.key?(code) && in_reach?(state.catalog[code], est, params)

        eff = est.effective(code, state.now)
        next false if eff >= Impact.mastered_for(th, state.catalog, code)

        focus.include?(code) || eff < Impact.mid_for(th, state.catalog, code) || est.due?(code, state.now)
      end
    end

    # Drilling something far above the learner's level only frustrates: RCs more than `level_cap` levels above the
    # estimate wait until the estimate catches up (frontier uses the same cap).
    def in_reach?(info, est, params) = info.cefr_index <= est.level_index + params.selector.level_cap

    RECENT_GROUPS = 4

    # Burst, then space: an RC that was met for the first time or missed a moment ago is repeated in the same round (different sentence, other words),
    # at least `min_gap` items later and at most `repeats` times. Returns the RC code or nil.
    def burst_pick(est, state, session, params)
      cfg = params.burst
      return nil unless cfg.repeats.to_i.positive?

      items = session.items.to_a
      last = {}
      counts = Hash.new(0)
      items.each_with_index { |s, i| last[s.rc_code] = i; counts[s.rc_code] += 1 }
      th = params.thresholds
      candidates = last.select do |code, i|
        st = state.states[code]
        info = state.catalog[code]
        next false unless st && info && st.last_seen_at && (state.now - st.last_seen_at) <= cfg.window_minutes * 60
        next false unless st.consecutive_correct.zero? || st.n <= 1
        next false if counts[code] > cfg.repeats || items.size - 1 - i < cfg.min_gap

        in_reach?(info, est, params) && est.effective(code, state.now) < th.mastered
      end
      # One rule behind several rule-contexts (Learning::RuleFamilies): a miss also brings its siblings into the same round, side by side.
      siblings = {}
      candidates.to_a.each do |code, i|
        next unless state.states[code].consecutive_correct.zero? # a miss, not a first meeting

        RuleFamilies.siblings(code).each do |sib|
          next if counts.key?(sib) || candidates.key?(sib) || !state.catalog[sib] || !in_reach?(state.catalog[sib], est, params)

          siblings[sib] = i
        end
      end
      # the missed rule-context and its unseen siblings: least seen this round first, then the weakest sibling
      candidates.merge(siblings).min_by { |code, i| [ counts[code], i, est.effective(code, state.now), code ] }&.first
    end

    def drill(est, state, session, rng, params)
      burst = burst_pick(est, state, session, params)
      return ([ burst ] + drill_order(est, state, session, rng, params)).uniq if burst

      drill_order(est, state, session, rng, params)
    end

    def drill_order(est, state, session, rng, params)
      sel = params.selector
      th = params.thresholds
      focus = session.focus
      eligible = drill_eligible(est, state, params, focus: focus)
      # Weakness weighted by how much the topic hurts the learner's German (Learning::Impact), topics balanced instead of counted by their
      # number of rule-contexts: an equally weak word order or preposition comes before an adjective ending.
      damp = Impact.topic_damping(eligible, state.catalog)
      need = ->(c) { (1.0 - est.effective(c, state.now)) * Impact.for_code(state.catalog, c) }
      by_eff = eligible.sort_by { |c| [ -need.call(c), c ] }
      by_priority = eligible.sort_by do |c|
        [ -Scheduler.priority(state.states[c], est.effective(c, state.now), state.now, params) * Impact.for_code(state.catalog, c) * damp[c], c ]
      end

      # Rule-contexts of one family (the ten reflexive-pronoun cells, for example) are drilled one after the other otherwise: the family of the
      # last picks waits behind other families as long as another candidate exists.
      recent_groups = (state.recent_served.first(RECENT_GROUPS).map(&:rc_code) + session.drill_items.last(RECENT_GROUPS).map(&:rc_code)).filter_map { |c| state.catalog[c]&.group }.to_set
      spread = ->(list) { list.partition { |c| !recent_groups.include?(state.catalog[c]&.group) }.flatten }
      by_priority = spread.call(by_priority)

      hot = hot_pick(eligible, state, session)
      return ([ hot ] + by_priority).uniq if hot

      guaranteed = guarantee_count(session.drill_total, sel)
      done = session.drill_items.size
      weak_now = by_eff.select { |c| est.effective(c, state.now) < Impact.mid_for(th, state.catalog, c) }
      # The weak rule-contexts of the other topics come first; anything else only once the guaranteed weak slots are filled.
      after = sel.contrast_after.to_i
      contrast = after.positive? ? contrast_pick(est, state, session, by_priority, after: after) : nil
      return ([ contrast ] + by_priority).uniq if contrast

      focus_now = by_eff.select { |c| focus.include?(c) }.first(sel.focus_size)
      focus_now = weak_now.first(sel.focus_size) if focus_now.empty?

      if done < guaranteed && !focus_now.empty?
        first = stride_pick(focus_now, session)
        return ([ first ] + (focus_now - [ first ]) + (by_priority - focus_now)).uniq
      end

      pool = by_priority - focus_now
      pool = by_priority if pool.empty?
      first = weighted_pick(pool.first(sel.drill_weights.size), sel.drill_weights, rng)
      ([ first ] + by_priority).compact.uniq
    end

    HOT_MIN_RECENT = 4     # answers in the recent window before a rule counts as "hot"
    HOT_ERROR_RATE = 0.5   # more than this share wrong in that window
    HOT_PER_ROUND = 2      # drill slots a round gives to hot rules at most (never twice in a row)

    # A rule the learner keeps getting wrong (more than half of the recent answers, say n-Deklination) gets first pick of the drill slots, the
    # worst first, at most HOT_PER_ROUND times a round and not right after itself; everything else follows the normal order.
    def hot_pick(eligible, state, session)
      hot = eligible.filter_map do |code|
        recent = state.states[code]&.recent.to_s
        next if recent.size < HOT_MIN_RECENT

        rate = recent.count("0").fdiv(recent.size)
        [ code, rate ] if rate > HOT_ERROR_RATE
      end
      return nil if hot.empty?

      codes = hot.sort_by { |code, rate| [ -rate, code ] }.map(&:first)
      return nil if session.drill_items.count { |s| codes.include?(s.rc_code) } >= HOT_PER_ROUND

      last = session.drill_items.last&.rc_code
      codes.find { |code| code != last }
    end

    # Interleaving: when the last items were all of one topic (genitive, say), the learner knows the case from the choice of exercise, not from the
    # sentence. The next item then comes from a practised rule-context of another topic (due or weakest first, else a secure one to review).
    def contrast_pick(est, state, session, by_priority, after: 2)
      recent = (session.items.reverse + state.recent_served).first(after).map { |s| state.catalog[s.rc_code]&.topic }
      return nil unless recent.size == after && recent.compact.uniq.size == 1

      topic = recent.first
      other = ->(code) { (info = state.catalog[code]) && info.topic != topic }
      by_priority.find(&other) || review(est, state, session).find(&other)
    end

    def guarantee_count(drill_total, sel)
      (sel.guarantee_numerator * drill_total).fdiv(sel.guarantee_denominator).ceil
    end

    # Several focus RCs share the guaranteed picks, the weakest receiving the most (weights 3,2,1; ties to the weakest).
    def stride_pick(focus_now, session)
      counts = session.drill_items.group_by(&:rc_code).transform_values(&:size)
      weights = (focus_now.size).downto(1).to_a
      focus_now.each_index.min_by { |i| [ counts.fetch(focus_now[i], 0).fdiv(weights[i]), i ] }.then { |i| focus_now[i] }
    end

    def weighted_pick(codes, weights, rng)
      return nil if codes.empty?

      w = weights.first(codes.size)
      roll = rng.rand * w.sum
      codes.each_with_index do |code, i|
        roll -= w[i]
        return code if roll < 0
      end
      codes.last
    end

    # --- frontier ------------------------------------------------------------------------------------------------

    def frontier_candidates(est, state, params)
      sel = params.selector
      th = params.thresholds
      cap = est.level_index + sel.level_cap
      topic_attempts = Hash.new(0)
      state.states.each { |code, st| (info = state.catalog[code]) && topic_attempts[info.topic] += st.n }

      list = state.catalog.select do |info|
        st = state.states[info.code]
        # Not yet tried by the learner: new ground even when its siblings make it look known (WO.NS.RELATIV was never asked because the
        # other word-order rules made it look mastered; owner, 2026-12-20: "if nothing is due something new should be learned").
        (st.nil? || st.n < sel.frontier_max_attempts) && info.cefr_index <= cap &&
          info.prerequisites.all? { |pre| !state.catalog.key?(pre) || (state.states.key?(pre) && est.effective(pre, state.now) >= th.prereq) }
      end
      # Above the learner's level: the further, the later. At or below it, an unseen rule-context is a gap, not old news: it competes with the
      # learner's own level (a new word-order rule at A2 reaches a B1 learner). Among those, the topic practised least for its impact first.
      list.sort_by do |info|
        st = state.states[info.code]
        [ [ info.cefr_index - est.level_index, 0 ].max, st ? 1 : 0, topic_attempts[info.topic] / Impact.of(info.topic), info.cefr_index, info.position ]
      end.map(&:code)
    end

    # --- consolidate ---------------------------------------------------------------------------------------------

    # The easy majority of a round (Learning::Challenge). In this order: a rule-context missed a moment ago (burst: it comes back a few items
    # later), then the half-known rule-contexts that are DUE (effective mastery at or above challenge.hard_below; most overdue first: the
    # spaced repeat at the edge of forgetting, like Memrise's watering), secure ones included when due. Rule-contexts that are not due are only
    # added while the learner is under the target accuracy (then an easy, not yet secure one is better than something hard); otherwise the
    # slot falls through to new material (Selection::FALLBACKS), as Memrise plants new words once the reviews are done. Not twice in one round.
    def consolidate(est, state, session, params)
      burst = burst_pick(est, state, session, params)
      seen = session.items.map(&:rc_code).to_set
      mastered = params.thresholds.mastered
      acc = Challenge.accuracy(state.results, params)
      struggling = acc && acc < params.challenge.target
      half_known = state.states.keys.select do |code|
        info = state.catalog[code]
        info && in_reach?(info, est, params) && !seen.include?(code) && Challenge.consolidating?(est.effective(code, state.now), params)
      end
      due, rest = half_known.partition { |code| est.due?(code, state.now) }
      due = due.sort_by { |code| [ -Scheduler.overdue_factor(state.states[code], state.now, params) * Impact.for_code(state.catalog, code), code ] }
      rest = struggling ? rest.select { |code| est.effective(code, state.now) < mastered }.sort_by { |code| [ state.states[code].last_seen_at.to_f, code ] } : []
      ([ burst ] + due + rest).compact.uniq
    end

    # --- review --------------------------------------------------------------------------------------------------

    def secure_codes(est, state)
      mastered = est.params.thresholds.mastered
      state.states.keys.select { |c| state.catalog.key?(c) && est.effective(c, state.now) >= mastered }
    end

    # Secure rule-contexts worth a repeat. A learner usually has only a handful of them, so the order decides what they see over and over:
    # not twice in one session, then the ones that are really DUE first, then the ones served longest ago (a rotation through all of them,
    # instead of the same rule-context every session), and only then the earliest due date. Rule-contexts seen in the last REVIEW_COOLDOWN
    # seconds go last, never out: a review slot must still find a target.
    REVIEW_COOLDOWN = 3 * 3600

    # A secure rule-context that is NOT due is no review: it was served anyway once nothing else was left ("Ich besuche euch wirklich gern …
    # here we go again with the euch / uns that I already fully master", owner, 2026-12-20). So: the due secure ones first, then the rules
    # that are new (never or barely tried), then the ones started but not yet secure (weakest first, whether due or not: these are
    # where learning happens), and only then, if nothing else is left, a secure one that is not due.
    def review(est, state, session)
      seen_in_session = session.items.map(&:rc_code).to_set
      served_at = {} # position in the learner's history, 0 = most recent
      state.recent_served.each_with_index { |s, i| served_at[s.rc_code] ||= i }
      secure = secure_codes(est, state).sort_by do |code|
        st = state.states[code]
        recent = st.last_seen_at && (state.now - st.last_seen_at) < REVIEW_COOLDOWN
        [ seen_in_session.include?(code) ? 1 : 0, recent ? 1 : 0, est.due?(code, state.now) ? 0 : 1, -served_at.fetch(code, 100_000),
          (st.due_at || st.last_seen_at || state.now).to_f, code ]
      end
      due, idle = secure.partition { |code| !seen_in_session.include?(code) && est.due?(code, state.now) }
      secure_set = secure.to_set
      unsettled = state.states.keys.select do |code|
        info = state.catalog[code]
        info && !secure_set.include?(code) && !seen_in_session.include?(code) && in_reach?(info, est, est.params) && state.states[code].n.positive?
      end.sort_by { |code| [ est.effective(code, state.now), code ] }
      # nothing due: something NEW is learned before anything known is repeated (owner, 2026-12-20: "if nothing is due something new
      # should be learned!!!")
      fresh = frontier_candidates(est, state, est.params).reject { |code| seen_in_session.include?(code) || secure_set.include?(code) }
      (due + fresh + unsettled + idle).uniq
    end

    # --- placement -----------------------------------------------------------------------------------------------

    # Walk up from A1: RCs of the target level first, not in a rule used by the last two items, unattempted before
    # attempted, rules with the fewest attempts first (coverage), taxonomy order last.
    def placement(est, state, session, params)
      target = Catalog.level_index(PlacementMath.target_level(state.results, params: params))
      recent_rules = (session.items.reverse + state.recent_served).first(2).filter_map { |s| state.catalog[s.rc_code]&.rule_code }
      rule_attempts = Hash.new(0)
      state.states.each { |code, st| (info = state.catalog[code]) && rule_attempts[info.rule_code] += st.n }

      state.catalog.sort_by do |info|
        dist = info.cefr_index - target
        [ dist.abs * 2 + (dist.negative? ? 0 : 1), recent_rules.include?(info.rule_code) ? 1 : 0, state.states.key?(info.code) ? 1 : 0,
          rule_attempts[info.rule_code], info.position ]
      end.map(&:code)
    end

    # --- last resort -----------------------------------------------------------------------------------------------

    # Practised RCs first (least recently seen), then everything else by closeness to the learner's level.
    # Last resort when drill, frontier and review found nothing servable. Rule-contexts that are not yet secure come first (the stalest of them first);
    # secure ones (euch/uns after eight right answers, next due in weeks) only when nothing else exists, never as a "drill".
    def any(est, state, params = nil)
      mastered = params ? params.thresholds.mastered : 0.75
      practised = state.states.keys.select { |c| state.catalog.key?(c) }
                       .sort_by { |c| [ est.effective(c, state.now) >= mastered ? 1 : 0, state.states[c].last_seen_at.to_f, c ] }
      rest = state.catalog.sort_by { |i| [ (i.cefr_index - est.level_index).abs, i.position ] }.map(&:code) - practised
      practised + rest
    end
  end
end
