module Learning
  # GET /me/progress (schema Progress): the numbers behind the level note and the placement progress (AC-12). The level is
  # exposed only once the placement is reliable (20 attempts).
  module ProgressSummary
    module_function

    def call(user, at: Time.current, params: Config.params, catalog: CatalogCache.fetch, registry: Grammar::Registry.current)
      states = MasteryStore.load(user)
      est = Estimator.new(catalog: catalog, states: states, level: user.level_estimate, params: params)
      topic_titles = registry.taxonomy.topics.to_h { |t| [ t.id, t.title_de ] }
      seen = states.keys.filter_map { |code| catalog[code] }
      week = PointsEvent.where(user_id: user.id, week_key: Leaderboards::Period.week_key(at)).sum(:points)
      {
        level_estimate: user.public_level_estimate, placement_done: user.placement_done?, placement_target: User::PLACEMENT_TARGET,
        attempts_count: user.attempts_count, correct_count: user.correct_count, points_total: user.points_total, points_week: week,
        sessions_completed: user.learning_sessions.completed.count,
        distinct_rules_seen: seen.map(&:rule_code).uniq.size,
        cefr_levels_seen: seen.map(&:cefr).uniq.sort_by { |c| Catalog.level_index(c) },
        topics: catalog.topics.map do |topic|
          codes = catalog.select { |i| i.topic == topic }.map(&:code)
          { id: topic, title: topic_titles[topic] || topic.to_s, mastery: est.weighted_mean(codes, at)&.clamp(0.0, 1.0)&.round(3),
            attempts: codes.sum { |c| states[c]&.n.to_i } }
        end
      }
    end
  end
end
