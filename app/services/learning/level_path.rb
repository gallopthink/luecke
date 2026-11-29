module Learning
  # "How far to the next level?" for the Stärken page. It reads the same numbers PlacementMath uses to decide the level, so the page never
  # contradicts the level badge: a level is reached when the mean mastery of its practised rule-contexts (each weighing at most `weight_cap`
  # attempts) is at least `placement.pass`, with every lower level at least `lower_pass`.
  #
  # The effort estimate answers "how many more exercises at your usual accuracy lift that mean over the line":
  #   mean' = (M + a*x) / (W + x) >= pass   =>   x >= (pass*W - M) / (a - pass)      (W = weight, M = weighted mastery sum of the next level)
  module LevelPath
    ACCURACY_FLOOR = 0.7
    ACCURACY_CEIL = 0.95
    FOCUS = 3

    module_function

    def call(user, at: Time.current, params: Config.params, catalog: CatalogCache.fetch, states: nil)
      states ||= MasteryStore.load(user)
      level = user.level_estimate || "A1"
      index = Catalog.level_index(level) || 0
      est = Estimator.new(catalog: catalog, states: states, level: level, params: params, neutral_prior: params.prior.neutral)
      p = params.placement
      nxt = Catalog::LEVELS[index + 1]
      base = { level: level, next_level: nxt, score: user.level_score.to_f }
      return base.merge(done: true) unless nxt

      by_level = rows_by_level(catalog, states, est, p)
      row = by_level.fetch(nxt)
      accuracy = accuracy_for(user)
      needed = attempts_needed(row, p, accuracy)
      next_infos = catalog.select { |i| i.cefr == nxt }
      solid = next_infos.count { |i| states.key?(i.code) && est.p_hat(i.code) >= p.pass }
      base.merge(
        done: false, progress: progress_fraction(row, params, p), attempts_needed: needed, accuracy: accuracy.round(2),
        mean: row[:mean]&.round(3), pass: p.pass, rcs_total: next_infos.size, rcs_solid: solid, rcs_started: next_infos.count { |i| states.key?(i.code) },
        focus: focus_rcs(next_infos, states, est, at, params), blockers: blockers(by_level, index, catalog, states, est, at, params, p)
      )
    end

    # { "A1" => { n:, w:, m:, mean: } } over the practised rule-contexts of each level (neutral prior, as the level estimate).
    def rows_by_level(catalog, states, est, p)
      Catalog::LEVELS.to_h do |lvl|
        rs = catalog.select { |i| i.cefr == lvl && states.key?(i.code) }
        n = rs.sum { |i| states[i.code].n }
        w = rs.sum { |i| [ states[i.code].n, p.weight_cap ].min }
        m = rs.sum { |i| est.p_hat(i.code) * [ states[i.code].n, p.weight_cap ].min }
        total = catalog.count { |i| i.cefr == lvl }
        [ lvl, { n: n, w: w, m: m, mean: w.positive? ? m / w.to_f : nil, started: rs.size, need: (p.cover_min * total).ceil } ]
      end
    end

    def progress_fraction(row, params, p)
      PlacementMath.next_progress(row, params).round(3)
    end

    def accuracy_for(user)
      return 0.8 if user.attempts_count.to_i < 10

      (user.correct_count.to_f / user.attempts_count).clamp(ACCURACY_FLOOR, ACCURACY_CEIL)
    end

    def attempts_needed(row, p, accuracy)
      by_mean = row[:w].zero? ? 0 : [ ((p.pass * row[:w]) - row[:m]) / (accuracy - p.pass), 0 ].max
      by_min = [ p.min_attempts - row[:n], 0 ].max
      by_cover = [ row[:need].to_i - row[:started].to_i, 0 ].max * p.min_attempts # every missing rule needs a few answers of its own
      [ by_mean.ceil, by_min, by_cover ].max
    end

    # Weakest rule-contexts of the next level first (practised ones by mastery, then the ones never tried in taxonomy order).
    def focus_rcs(infos, states, est, at, params)
      practised, fresh = infos.partition { |i| states.key?(i.code) }
      weak = practised.sort_by { |i| est.effective(i.code, at) }.first(FOCUS)
      (weak + fresh.sort_by(&:position)).first(FOCUS).map do |i|
        { code: i.code, title: i.title.to_s, mastery: states.key?(i.code) ? est.effective(i.code, at).clamp(0.0, 1.0).round(3) : nil, attempts: states[i.code]&.n.to_i }
      end
    end

    # A lower level below `lower_pass` blocks the next one; its weakest rule-contexts are what to repair first.
    def blockers(by_level, index, catalog, states, est, at, params, p)
      Catalog::LEVELS.first(index + 1).filter_map do |lvl|
        row = by_level.fetch(lvl)
        next if row[:w].zero? || row[:mean] >= p.lower_pass

        weakest = catalog.select { |i| i.cefr == lvl && states.key?(i.code) }.min_by(2) { |i| est.effective(i.code, at) }
        { level: lvl, mean: row[:mean].round(3), rcs: weakest.map { |i| { code: i.code, title: i.title.to_s } } }
      end
    end
  end
end
