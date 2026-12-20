module Learning
  # Picks one exercise for a target rule-context (docs/02-architecture.md 6.3 "Exercise choice"):
  #   1. candidates of the RC that the learner has never seen, within the tier window
  #   2. hard variety filters (Variety), relaxed in a fixed order only when they empty the set
  #   3. fallbacks: unseen exercises of neighbour RCs, then the least recently seen exercise of the RC outside the
  #      last 50 (never inside the last `recent_floor`, default 10)
  #   4. soft score + weighted draw among the best `top_k` (seeded rng)
  module ExerciseChooser
    Choice = Data.define(:candidate, :rc_code, :fallback, :relaxed, :cause)

    MAX_NEIGHBOURS = 6
    SOFT_RULES = 2 # Variety::RELAX_ORDER starts with e and d (register, domain)
    MAX_TIER = 5

    module_function

    # Relaxation walks Variety::RELAX_ORDER one rule at a time. At every level ALL sources are tried before the next
    # rule gives way: unseen exercises of the RC, unseen exercises of its neighbours (windows measured on the TARGET
    # rule-context's history, never on the neighbour's); only when no exercise is unseen anywhere, repeats of the RC and of
    # its neighbours, again under the windows (D-4, AC-19..21).
    #
    # Items served through a neighbour fallback are recorded under the rule-context that owns them (D-6), so the variety windows of
    # the target look at the history of every rule-context its candidates can belong to (`Env#related`); otherwise a fallback could
    # repeat a frame or noun it showed a moment ago.
    def choose(rc_code:, state:, session:, pool:, rng:, params: Params.default, coverage: FrameCoverage.shipped)
      env = Env.new(state, session, pool, rng, params, coverage)
      own = servable(pool.candidates(rc_code), env)
      neighbours = state.catalog.neighbours(rc_code).first(MAX_NEIGHBOURS).map { |info| [ info.code, servable(pool.candidates(info.code), env) ] }
      env.related = ([ rc_code ] + neighbours.map(&:first) + (own + neighbours.flat_map(&:last)).filter_map(&:primary_rc)).to_set
      texts = recent_texts(state, params)
      sentences = state.recent_served.filter_map(&:sentence_key).to_set
      fresh = ->(cands) { cands.reject { |c| state.served_ids.include?(c.id) || (c.text_key && texts.include?(c.text_key)) || (c.sentence_key && sentences.include?(c.sentence_key)) } }
      levels = (0..Variety::RELAX_ORDER.size).map { |n| Variety::RELAX_ORDER.first(n) }

      replenished = false
      levels.each do |relaxed|
        # Before a neighbour rule-context is used or a hard window (head lemma, frame) gives way, the pool is asked for a fresh exercise
        # of the target itself (D-4). Only a pool that can make one (mock provider, see ActiveRecordPool#replenish) answers; otherwise
        # the supply fallback and the relaxation apply as before.
        if !replenished && relaxed.size >= SOFT_RULES && replenish?(pool, env)
          replenished = true
          own = servable(pool.candidates(rc_code), env) if replenish(pool, rc_code, own, env)
        end

        found = pick_from(fresh.call(own), rc_code, rc_code, env, relaxed)
        return found.with(fallback: nil) if found

        next if relaxed.size < SOFT_RULES # domain/register variety gives way before a neighbour RC is used

        neighbours.each do |code, cands|
          found = pick_from(fresh.call(cands), code, rc_code, env, relaxed)
          return found.with(fallback: :neighbour) if found
        end
      end

      levels.each do |relaxed|
        stale = least_recent(own, rc_code, rc_code, env, relaxed)
        return stale if stale

        neighbours.each do |code, cands|
          found = least_recent(cands, code, rc_code, env, relaxed)
          return found.with(fallback: :neighbour) if found
        end
      end
      nil
    end

    Env = Struct.new(:state, :session, :pool, :rng, :params, :coverage, :related)

    def replenish?(pool, env) = env.params.variety.replenish && pool.respond_to?(:replenish)

    # Asks the pool for a new exercise whose frame and head lemma are outside the target rule-context's windows.
    def replenish(pool, rc_code, own, env)
      ctx = variety_context(rc_code, own, env)
      pool.replenish(rc_code, avoid_frames: ctx.served_rc.first(ctx.window).map(&:frame_id).uniq,
                              avoid_lemmas: ctx.served_rc.first(ctx.lemma_window).filter_map(&:head_lemma).uniq)
    end

    def usable(cands, state)
      return cands if state.excluded_ids.empty?

      cands.reject { |c| state.excluded_ids.include?(c.id) }
    end

    # Hidden exercises out; for a learner's very first exercise only A1 sentences (AC-11), in every fallback too.
    def servable(cands, env)
      cands = usable(cands, env.state)
      first_exercise?(env) ? cands.select { |c| c.cefr == "A1" } : cands
    end

    def first_exercise?(env) = env.state.attempts_count.zero? && env.session.items.empty?

    # Texts of every sentence in the loaded history of the learner: the same sentence with another gap answer must not come back
    # (D-5). The pool only forbids a text twice inside one rule-context, so the same text can exist under another rule-context.
    def recent_texts(state, _params)
      state.recent_served.filter_map(&:text_key).to_set
    end

    # Steps 1, 2 and 4 on one candidate set at one relaxation level; nil when the set is empty or nothing passes.
    # `ctx_rc` is the TARGET rule-context: its tier ladder and its served history (windows) apply even when the candidates
    # come from a neighbour; `src_rc` is where the candidates come from (soft score: own-RC exercises preferred).
    def pick_from(cands, src_rc, ctx_rc, env, relaxed)
      return nil if cands.empty?

      ctx = variety_context(ctx_rc, cands, env)
      desired = env.state.states[ctx_rc]&.tier || 1
      last_tier = ctx.served_rc.first&.tier || desired
      floor = [ desired, last_tier ].min
      allowed = cands.select { |c| c.tier >= floor && c.tier <= ceiling(ctx_rc, desired, env) }
      allowed = cands.select { |c| c.tier >= floor } if allowed.empty?
      allowed = cands if allowed.empty?

      groups = allowed.group_by(&:tier).sort_by { |tier, _| [ (tier - desired).abs, tier ] }.map(&:last)
      result = groups.lazy.map { |group| Variety.filter(group, ctx, relax: false, relaxed: relaxed) }.find { |r| !r.candidates.empty? }
      return nil unless result

      Choice.new(candidate: draw(result.candidates, src_rc, desired, env), rc_code: src_rc, fallback: nil,
                 relaxed: result.relaxed, cause: result.cause)
    end

    # AC-18: while the RC is weak (effective <= 0.35) the difficulty must not go up.
    def ceiling(rc_code, desired, env)
      return MAX_TIER unless env.state.states.key?(rc_code)

      weak = env.state.estimator(env.params).effective(rc_code, env.state.now) <= env.params.thresholds.weak
      weak ? desired : MAX_TIER
    end

    def variety_context(rc_code, cands, env)
      v = env.params.variety
      related = env.related || [ rc_code ]
      served_rc = env.state.recent_served.select { |s| related.include?(s.rc_code) }
      window = env.coverage.window(rc_code) || FrameCoverage.window_for_count(cands.map(&:frame_id).uniq.size)
      window = [ window, v.frame_window ].min
      session_items = env.session.items
      Variety::Context.new(served_rc: served_rc, session_rc: session_items.select { |s| related.include?(s.rc_code) },
                           session_recent: session_items.reverse, window: window, lemma_window: v.lemma_window,
                           session_lemma_window: v.session_lemma_window)
    end

    # Weighted draw among the top_k by soft score. Deterministic for a given rng state.
    def draw(cands, rc_code, desired_tier, env)
      sel = env.params.selector
      deficit = work_deficit(env)
      lemmas = lemma_counts(env)
      skeletons = skeleton_counts(env)
      due = env.state.respond_to?(:due_words) ? env.state.due_words : Set.new
      scored = cands.map { |c| [ soft_score(c, rc_code, desired_tier, deficit, lemmas, skeletons, due), c ] }
      top = scored.sort_by { |score, c| [ -score, c.id.to_s ] }.first(sel.top_k)
      weights = top.each_index.map { |i| top.size - i }
      roll = env.rng.rand * weights.sum
      top.each_with_index do |(_, cand), i|
        roll -= weights[i]
        return cand if roll < 0
      end
      top.last.last
    end

    LEMMA_REPEAT_PENALTY = 0.3 # per earlier appearance of the same head word among the learner's loaded history, up to LEMMA_REPEAT_CAP
    # up to 10 (3.0 points): more than the 2.0 of the slot's own rule, so a word met ten times gives way even to a neighbour rule's
    # sentence (owner, 2026-12-19: "eines neuen Mitglieds … I see Mitglied so many times, this can't be possible with the thousands of
    # sentences we have": the only neuter person noun of many generated frames, 25 of the learner's sentences)
    LEMMA_REPEAT_CAP = 10

    SKELETON_REPEAT_PENALTY = 1.2 # per recent exercise built on the same sentence frame ("Mit guten Argumenten überzeugen wir ___ ...")
    SKELETON_REPEAT_CAP = 3
    SKELETON_WINDOW = 60
    SKELETON_WORDS = 4

    # The carrier text of an exercise: its first words before the gap and its last words after it. Two sentences that share one of
    # them read as the same template with other nouns swapped in, even though their full texts differ.
    def skeleton_keys(text_key)
      return [] unless text_key

      before, after = text_key.split("___", 2)
      keys = []
      head = before.to_s.split.first(SKELETON_WORDS)
      keys << "h:#{head.join(' ')}" if head.size >= 3
      tail = after.to_s.gsub(/[[:punct:]]/, "").split.last(SKELETON_WORDS - 1)
      keys << "t:#{tail.join(' ')}" if tail.size >= 3
      keys
    end

    def skeleton_counts(env)
      recent = env.state.recent_served
      counts = recent.first(SKELETON_WINDOW).each_with_object(Hash.new(0)) do |s, h|
        skeleton_keys(s.text_key).each { |k| h[k] += 1 }
      end
      recent.first(CARRIER_WINDOW).each { |s| (k = carrier_key(s.text_key)) && counts[k] += 1 }
      counts
    end

    # The two words right before the gap and the word right after it: "unterstützen wir ___ gern". Sentences of one template keep this core
    # even when their opening changes ("Im Alltag …" / "Im neuen Projekt …"), so it is remembered over a longer stretch than the opening
    # (owner, 2026-12-05: "unterstützen is coming up a lot").
    CARRIER_WINDOW = 200

    def carrier_key(text_key)
      return nil unless text_key

      before, after = text_key.split("___", 2)
      left = before.to_s.gsub(/[[:punct:]]/, " ").split.last(2)
      right = after.to_s.gsub(/[[:punct:]]/, " ").split.first
      return nil if left.size < 2 || right.nil?

      "c:#{left.join(' ')}|#{right}".downcase
    end

    DUE_WORD_BONUS = 1.5

    def soft_score(cand, rc_code, desired_tier, work_deficit, lemma_counts = {}, skeleton_counts = {}, due_words = Set.new)
      score = cand.primary_rc == rc_code ? 2.0 : 0.0
      # a word the learner is relearning (missed or due in the word memory) is brought into the sentences: the same word, another context
      score += DUE_WORD_BONUS if due_words.any? && (due_words.include?(cand.head_lemma) || due_words.include?(cand.trigger_key))
      score += 1.0 / (1 + (cand.tier - desired_tier).abs)
      score += cand.work ? work_deficit : -work_deficit
      # vocabulary spread: a head word the learner has met often (Kollege, Freund ...) loses against one they have met less, in any rule-context
      score -= LEMMA_REPEAT_PENALTY * [ lemma_counts.fetch(cand.head_lemma, 0), LEMMA_REPEAT_CAP ].min if cand.head_lemma
      # ... and so do the other nouns of the sentence (owner, 2026-12-07: "the vocabulary used is too limited"): pronoun and jemand/man
      # sentences have no noun in the gap, their context nouns were never counted
      context = context_nouns(cand.text_key)
      score -= CONTEXT_REPEAT_PENALTY * [ context.sum { |n| lemma_counts.fetch("ctx:#{n}", 0) }, CONTEXT_REPEAT_CAP ].min
      # the owner's people balance (data/grammar/noun_balance.yml): more family and varied jobs, fewer office staples
      nouns = (context + [ cand.head_lemma.to_s.downcase ]).to_set
      score += NOUN_BALANCE_STEP if nouns.intersect?(noun_balance[:more])
      score -= NOUN_BALANCE_STEP if nouns.intersect?(noun_balance[:less])
      repeats = (skeleton_keys(cand.text_key) + [ carrier_key(cand.text_key) ].compact).sum { |k| skeleton_counts.fetch(k, 0) }
      score -= SKELETON_REPEAT_PENALTY * [ repeats, SKELETON_REPEAT_CAP ].min
      score - (0.05 * cand.served_count) - (0.3 * cand.reports_count)
    end

    # How often each head word appears in the learner's loaded history (every rule-context, newest 300 items).
    def lemma_counts(env)
      env.state.recent_served.first(CONTEXT_WINDOW).each_with_object(Hash.new(0)) do |s, h|
        h[s.head_lemma] += 1 if s.head_lemma
        context_nouns(s.text_key).each { |n| h["ctx:#{n}"] += 1 }
      end.tap do |h|
        env.state.recent_served.drop(CONTEXT_WINDOW).each { |s| h[s.head_lemma] += 1 if s.head_lemma }
      end
    end

    NOUN_BALANCE_STEP = 0.6
    NOUN_BALANCE_FILE = File.expand_path("../../data/grammar/noun_balance.yml", __dir__)

    def noun_balance
      @noun_balance ||= begin
        raw = File.exist?(NOUN_BALANCE_FILE) ? YAML.safe_load_file(NOUN_BALANCE_FILE) : {}
        { more: Array(raw["more"]).map { |w| w.to_s.downcase }.to_set, less: Array(raw["less"]).map { |w| w.to_s.downcase }.to_set }
      end
    end

    CONTEXT_REPEAT_PENALTY = 0.25
    CONTEXT_REPEAT_CAP = 4
    CONTEXT_WINDOW = 100

    # The nouns around the gap ("im alltag unterstützen wir ___ beim umzug gern" -> alltag, umzug): words of the text key (lower case) that
    # are a lexicon noun or its plural.
    def context_nouns(text_key)
      return [] unless text_key

      text_key.to_s.dup.force_encoding(Encoding::UTF_8).split(/[^[:alpha:]]+/).select { |w| noun_words.include?(w) }.uniq
    end

    def noun_words
      @noun_words ||= Grammar::Registry.current.lexicon.nouns.flat_map { |n| [ n.lemma, n.plural ].compact }.map(&:downcase).to_set
    end

    # Positive when work-related sentences are under-represented among the last 20 served.
    def work_deficit(env)
      recent = env.state.recent_served.first(20)
      return 0.0 if recent.size < 5

      share = recent.count { |s| s.domain.to_s.start_with?("arbeit") }.fdiv(recent.size)
      (env.params.selector.work_share_target - share).clamp(-0.5, 0.5)
    end

    # Least recently seen exercise outside the recent floor (prefers items outside the last 50), under the variety windows
    # of the target rule-context at the given relaxation level.
    def least_recent(cands, src_rc, ctx_rc, env, relaxed)
      return nil if cands.empty?

      state = env.state
      rank = {}
      state.recent_served.each_with_index { |s, i| rank[s.exercise_id] ||= i }
      floor = env.params.variety.recent_floor
      window = env.params.variety.no_repeat_window
      seen = cands.select { |c| state.served_ids.include?(c.id) }
      return nil if seen.empty?

      aged = ->(c) { rank.fetch(c.id, Float::INFINITY) }
      pool = seen.select { |c| aged.call(c) >= window }
      pool = seen.select { |c| aged.call(c) >= floor } if pool.empty?
      return nil if pool.empty?

      result = Variety.filter(pool, variety_context(ctx_rc, cands, env), relax: false, relaxed: relaxed)
      return nil if result.candidates.empty?

      best = result.candidates.max_by { |c| [ aged.call(c), c.id.to_s ] }
      Choice.new(candidate: best, rc_code: src_rc, fallback: :least_recent, relaxed: result.relaxed, cause: :supply)
    end
  end
end
