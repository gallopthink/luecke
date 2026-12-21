module Learning
  # Cold start and level estimation (docs/02-architecture.md 6.2/6.3, AC-11/12). Pure.
  module PlacementMath
    # Placement climbs to C1 at most: C2 has only a few rules, too few for a short test to tell (C2 is reached through learning).
    TOP = Catalog::LEVELS.index("C1")
    Estimate = Data.define(:level, :score, :confidence, :reliable)

    module_function

    # The CEFR level the next placement item should come from, replaying the learner's answers (true = correct) in order:
    # start at A1, climb one level after `ramp_streak` consecutive correct answers, stay after one miss, step down when
    # `down_misses` of the last `down_window` answers were misses.
    def target_level(results, params: Params.default)
      p = params.placement
      index = 0
      streak = 0
      window = []
      results.each do |ok|
        window = (window + [ ok ]).last(p.down_window)
        if ok
          streak += 1
          if streak >= p.ramp_streak
            index = [ index + 1, TOP ].min
            streak = 0
            window = []
          end
        else
          streak = 0
          if window.count(false) >= p.down_misses
            index = [ index - 1, 0 ].max
            window = []
          end
        end
      end
      Catalog::LEVELS.fetch(index)
    end

    # rows: [{cefr:, n:, eff:}] one per practised RC (n = real attempt count, eff = effective mastery).
    # Highest level L whose RCs (>= min_attempts attempts combined) have a mean >= pass (each RC weighs min(n, weight_cap),
    # so drilling one weak RC cannot swamp a level), provided
    # every lower level that has data stays >= lower_pass. `score` interpolates towards the next level (0..5).
    def estimate(rows, attempts:, params: Params.default, totals: nil, hold_index: nil)
      p = params.placement
      by_level = Catalog::LEVELS.map do |lvl|
        rs = rows.select { |r| r[:cefr] == lvl }
        n = rs.sum { |r| r[:n] }
        w = rs.sum { |r| [ r[:n], p.weight_cap ].min }
        mean = w.positive? ? rs.sum { |r| r[:eff] * [ r[:n], p.weight_cap ].min } / w.to_f : nil
        { level: lvl, n: n, mean: mean, started: rs.size, need: totals ? (p.cover_min * totals.fetch(lvl, 0)).ceil : 0 }
      end

      best = best_level(by_level, p, coverage: true)
      # A level already reached stays while the quality on it still holds, even when too few of its rules were started to reach it today.
      best = hold_index if hold_index && best < hold_index && best_level(by_level, p, coverage: false) >= hold_index
      index = [ best, 0 ].max
      nxt = by_level[index + 1]
      frac = next_progress(nxt, params)
      base = best.negative? ? (by_level.first[:mean] || 0.0) / p.pass : 1.0
      score = best.negative? ? [ base, 0.99 ].min : [ index + 1 + frac, 5.0 ].min
      confidence = [ attempts.fdiv(params.placement_target), 1.0 ].min
      Estimate.new(level: Catalog::LEVELS.fetch(index), score: score.round(3), confidence: confidence.round(3), reliable: attempts >= params.placement_target)
    end

    def best_level(by_level, p, coverage:)
      best = -1
      by_level.each_with_index do |row, i|
        break unless lower_levels_ok?(by_level.first(i), p.lower_pass)

        best = i if row[:n] >= p.min_attempts && row[:mean] >= p.pass && (!coverage || row[:started] >= row[:need])
      end
      best
    end

    # Progress 0..0.99 towards a level: the weaker of "how well the started rules go" and "how many of the needed rules are started".
    def next_progress(row, params)
      return 0.0 unless row && row[:mean]

      p = params.placement
      quality = (row[:mean] - params.thresholds.weak) / (p.pass - params.thresholds.weak)
      cover = row[:need].to_i.positive? ? row[:started].fdiv(row[:need]) : 1.0
      [ quality, cover ].min.clamp(0.0, 0.99)
    end

    def lower_levels_ok?(levels, lower_pass)
      levels.all? { |l| l[:n].zero? || l[:mean] >= lower_pass }
    end
  end
end
