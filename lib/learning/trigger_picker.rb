module Learning
  # Serves one exercise whose trigger (verb / preposition) is in the learner's focus set. Pure.
  # The focus triggers take turns inside a round: the one used least so far (and longest ago) comes next, never the same one twice in a row
  # while another is available, so every focus word is met several times per round with other words in between.
  module TriggerPicker
    CEFR = %w[A1 A2 B1 B2 C1 C2].freeze

    module_function

    def pick(state:, session:, pool:, rng:, params:)
      keys = state.focus_triggers
      return nil if keys.empty? || state.attempts_count.zero?

      items = session.items
      last_key = items.last&.trigger_key
      order = keys.each_with_index.sort_by do |key, i|
        [ key == last_key && keys.size > 1 ? 1 : 0, items.count { |s| s.trigger_key == key }, items.rindex { |s| s.trigger_key == key } || -1, i ]
      end.map(&:first)
      est = state.estimator(params)
      order.each do |key|
        cand = choose(key, state, items, pool, rng, params, est) or next
        return Pick.new(rc_code: cand.primary_rc, candidate: cand, slot_kind: "drill", planned_kind: "trigger", fallback: nil, relaxed: [], cause: nil)
      end
      nil
    end

    def choose(key, state, items, pool, rng, params, est)
      cap = CEFR.index(state.level.to_s) || 0
      cands = pool.trigger_candidates(key).reject { |c| state.excluded_ids.include?(c.id) }
      cands = cands.select { |c| (CEFR.index(c.cefr) || 0) <= cap }
      return nil if cands.empty?

      # A focus word is practised in the forms the learner has not secured yet (antworten + ihnen), not in the ones that are long mastered (antworten + euch);
      # mastered forms only when nothing else exists.
      mastered = params.thresholds.mastered
      open_forms = cands.reject { |c| state.states.key?(c.primary_rc) && est.effective(c.primary_rc, state.now) >= mastered }
      # One new thing at a time: the word is what is being learned, so it comes in a form whose rule the learner half knows already
      # (consolidating band, Learning::Challenge), not in a form that is new or weak too. Then any open form, then the mastered ones.
      known = open_forms.select { |c| state.states.key?(c.primary_rc) && Challenge.consolidating?(est.effective(c.primary_rc, state.now), params) }
      [ known, open_forms, cands ].uniq.each do |list|
        next if list.empty?

        found = choose_among(list, state, items, rng, params, est)
        return found if found
      end
      nil
    end

    def choose_among(cands, state, items, rng, params, est)
      texts = state.recent_served.filter_map(&:text_key).to_set
      sentences = state.recent_served.filter_map(&:sentence_key).to_set
      fresh = cands.reject { |c| state.served_ids.include?(c.id) || (c.text_key && texts.include?(c.text_key)) || (c.sentence_key && sentences.include?(c.sentence_key)) }
      # A focus word never brings back a sentence the learner has already had: with nothing unseen left for it, the normal selection takes
      # over (the corpus is large; showing "mittels diesem Knopf" a third time is worse than a new word).
      pool_ = fresh
      return nil if pool_.empty?

      recent = items.last(params.trigger.spacing_window)
      spaced = pool_.reject { |c| recent.any? { |s| s.frame_id == c.frame_id || (c.head_lemma && s.head_lemma == c.head_lemma) } }
      pool_ = spaced unless spaced.empty?
      draw(pool_, state, params, est, rng)
    end

    # Weighted draw among the best top_k: weaker rule-contexts and the learner's own level first.
    def draw(cands, state, params, est, rng)
      level = state.level.to_s
      scored = cands.map do |c|
        eff = state.states.key?(c.primary_rc) ? est.effective(c.primary_rc, state.now) : 0.5
        [ (1 - eff) + (c.cefr == level ? 0.3 : 0.0) - (0.05 * c.served_count), c ]
      end
      top = scored.sort_by { |score, c| [ -score, c.id.to_s ] }.first(params.selector.top_k)
      weights = top.each_index.map { |i| top.size - i }
      roll = rng.rand * weights.sum
      top.each_with_index do |(_, cand), i|
        roll -= weights[i]
        return cand if roll < 0
      end
      top.last.last
    end
  end
end
