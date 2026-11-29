module Learning
  # Stores today's snapshot of a learner (level score + effective mastery per practised rule-context) and finds the baseline the Stärken page
  # compares against. One row per user and day; calling it again the same day refreshes that row.
  module ProgressSnapshotter
    BASELINE_DAYS = 7
    TREND_POINTS = 14

    module_function

    def take!(user, at: Time.current, params: Config.params, catalog: CatalogCache.fetch, states: nil)
      states ||= MasteryStore.load(user)
      return nil if states.empty?

      est = Estimator.new(catalog: catalog, states: states, level: user.level_estimate, params: params)
      mastery = states.keys.to_h { |code| [ code, est.effective(code, at).clamp(0.0, 1.0).round(3) ] }
      day = at.to_date
      row = ProgressSnapshot.find_or_initialize_by(user_id: user.id, day: day)
      row.update!(level: user.level_estimate, level_score: user.level_score.to_f, attempts: user.attempts_count.to_i, mastery: mastery)
      row
    rescue ActiveRecord::RecordNotUnique
      ProgressSnapshot.find_by(user_id: user.id, day: day)
    end

    # The snapshot to compare with: the newest one at least BASELINE_DAYS old; else the oldest one that is not from today (so a learner who
    # started three days ago already sees movement); nil when there is no earlier day.
    def baseline(user, at: Time.current, days: BASELINE_DAYS)
      today = at.to_date
      older = ProgressSnapshot.where(user_id: user.id).where("day < ?", today)
      older.where("day <= ?", today - days).order(day: :desc).first || older.where("day >= ?", today - days).order(day: :asc).first
    end

    # The level score as the snapshot's retention-decayed mastery values put it: a long pause lowers it, practice lifts it again. This is what the
    # trend chart and the since-line show; user.level_score (what was learned, no forgetting) still decides the level itself.
    def retained_score(snapshot, states:, catalog: CatalogCache.fetch, params: Config.params)
      rows = snapshot.mastery.to_h.filter_map do |code, eff|
        info = catalog[code] or next
        n = states[code]&.n.to_i
        { cefr: info.cefr, n: n, eff: eff.to_f } if n.positive?
      end
      return snapshot.level_score.to_f if rows.empty?

      totals = Hash.new(0).tap { |h| catalog.each { |i| h[i.cefr] += 1 } }
      PlacementMath.estimate(rows, attempts: snapshot.attempts.to_i, params: params, totals: totals).score
    end

    # [[Date, retained level score], ...] oldest first, for the trend line.
    def retained_trend(user, at: Time.current, days: BASELINE_DAYS, states: MasteryStore.load(user), catalog: CatalogCache.fetch, params: Config.params)
      ProgressSnapshot.where(user_id: user.id).where("day <= ? AND day >= ?", at.to_date, at.to_date - days).order(:day).map do |snap|
        [ snap.day, retained_score(snap, states: states, catalog: catalog, params: params) ]
      end
    end

    # [[Date, level_score], ...] oldest first (the undecayed score).
    def trend(user, at: Time.current, days: BASELINE_DAYS)
      ProgressSnapshot.where(user_id: user.id).where("day <= ? AND day >= ?", at.to_date, at.to_date - days).order(:day).pluck(:day, :level_score)
    end
  end
end
