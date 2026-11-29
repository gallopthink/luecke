module Learning
  # What the end-of-round screen replays as a payoff: the points bar (scaled to the most this round could have given: every item right, every ß
  # typed, so only a perfect round fills it), and
  # a bar filling from where the learner stood when the round began to where they stand now. HTML only (the JSON recap in docs/openapi.yaml is unchanged).
  #
  # The bar is the placement ("Einstufung", 20 answers) until that is done, afterwards the same "way to the next level" number the
  # Stärken page shows (LevelPath). The starting value is stored in the round's plan (`path0`) when the round begins; a round without it
  # (started before this existed) shows the current value without animation. A bar never runs backwards on this screen: if mastery
  # slipped, it is drawn at the current value and the gain is 0.
  module RecapProgress
    module_function

    # Stored in the plan by Session.start. Cosmetic, so it must never stop a round from starting.
    def snapshot(user, states:, at:, params:, catalog:)
      path = LevelPath.call(user, at: at, params: params, catalog: catalog, states: states)
      { "level" => path[:level], "next" => path[:next_level], "progress" => path[:progress].to_f, "needed" => path[:attempts_needed].to_i }
    rescue StandardError => e
      Rails.logger.warn("RecapProgress.snapshot failed: #{e.class}: #{e.message}")
      nil
    end

    # improved: the rule-context codes whose mastery rose during the round (recap[:improved]); they are shown by title.
    def call(user, session, improved: [], params: Config.params, catalog: CatalogCache.fetch, at: Time.current)
      earned = session.points_earned.to_i
      total = user.points_total.to_i
      points = { earned: earned, from: [ total - earned, 0 ].max, to: total, scale: [ earned, round_max(session, params), 1 ].max }
      { points: points, bar: placement_bar(user, session) || level_bar(user, session, params, catalog, at),
        improved: top_improved(session, improved, params, catalog) }
    rescue StandardError => e
      Rails.logger.warn("RecapProgress.call failed: #{e.class}: #{e.message}")
      nil
    end

    # The most this round could have given: per answered item every decision right (Points.max_for), plus the ß bonus when an accepted answer
    # contains a ß.
    def round_max(session, params)
      bonus = params.points.eszett_bonus.to_i
      cefr_of = Points.cefr_lookup(CatalogCache.fetch)
      session.session_items.where.not(status: "replaced").includes(exercise: :rule_contexts).sum do |item|
        ex = item.exercise
        Points.max_for(rc_codes: ex.rule_contexts.map(&:code), band: ex.points_band.to_i, cefr_of: cefr_of) +
          (Array(ex.answers).any? { |a| a.to_s.include?("ß") } ? bonus : 0)
      end
    end

    # Only the rule-context(s) with the biggest gain of the round, several only when their gain is the same whole percentage.
    # [{ title:, from:, to: }] (mastery in percent before and after the round: one rule moves much more than a whole level does)
    def top_improved(session, codes, params, catalog)
      codes = Array(codes)
      return [] if codes.empty?

      moves = RecapBuilder.moves_for(session, params: params, catalog: catalog)
      gain = codes.to_h { |code| m = moves[code]; [ code, m ? ((m[:after] - m[:before]) * 100).round : 0 ] }
      best = gain.values.max
      codes.select { |code| gain[code] == best && moves[code] }.filter_map do |code|
        title = catalog[code]&.title.to_s.presence or next
        { title: title, from: (moves[code][:before] * 100).round.clamp(0, 100), to: (moves[code][:after] * 100).round.clamp(0, 100) }
      end.uniq { |entry| entry[:title] }
    rescue StandardError => e
      Rails.logger.warn("top_improved failed: #{e.class}: #{e.message}")
      []
    end

    def placement_bar(user, session)
      target = User::PLACEMENT_TARGET
      to = user.attempts_count.to_i
      from = [ to - session.answered_count.to_i, 0 ].max
      return nil if from >= target

      bar(:placement, from.fdiv(target), [ to, target ].min.fdiv(target))
    end

    # "Noch ~140 Übungen bis B1": the number counts down by what the round brought. Nothing when the level changed during the round (the
    # level-up screen says that) or the top level is reached.
    def level_bar(user, session, params, catalog, at)
      now = LevelPath.call(user, at: at, params: params, catalog: catalog)
      return nil if now[:done]

      start = Session.plan_of(session)[:path0]
      return nil if start && start["level"] != now[:level]

      needed = now[:attempts_needed].to_i
      before = start && start["needed"] ? [ start["needed"].to_i, needed ].max : needed
      { kind: "level", upcoming: now[:next_level], from: before, to: needed }
    end

    def bar(kind, from, to, upcoming: nil)
      from = [ from, to ].min
      { kind: kind.to_s, upcoming: upcoming, from: (from * 100).round, to: (to * 100).round }
    end
  end
end
