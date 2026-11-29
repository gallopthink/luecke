module Learning
  # GET /me/mastery and /staerken (docs/api-contract.md 2.x, schema MasteryMap). Per grammar topic: aggregate state and level
  # (evidence-weighted mean of the practised rule-contexts, `new` when none) and its rule-contexts with state, level (0..4,
  # the meter segments), counts and whether a repetition is due. Topics are ordered weakest first, unpractised last.
  #
  # Rule-contexts shown: everything the learner has practised, plus never-practised ones up to one CEFR level above the
  # (public or default A1) level estimate, so the list stays a map of what is relevant now, not the whole taxonomy.
  module MasteryMap
    STATE_ORDER = %w[weak mid good secure new].freeze

    module_function

    # baseline: { "RC.CODE" => mastery } of an earlier snapshot; adds `delta` (percentage points since then) to rows and topics.
    def call(user, at: Time.current, params: Config.params, catalog: CatalogCache.fetch, registry: Grammar::Registry.current, baseline: nil)
      states = MasteryStore.load(user)
      est = Estimator.new(catalog: catalog, states: states, level: user.level_estimate, params: params)
      ceiling = Catalog.level_index(user.level_estimate || "A1").to_i + 1
      topic_titles = registry.taxonomy.topics.sort_by(&:position).to_h { |t| [ t.id, t.title_de ] }

      topics = catalog.group_by(&:topic).filter_map do |topic_id, infos|
        rcs = infos.select { |i| states.key?(i.code) || i.cefr_index <= ceiling }
        next if rcs.empty?

        rows = rcs.map { |i| rc_row(i, states[i.code], est, at, params, baseline) }
        mean = est.weighted_mean(rcs.map(&:code), at)
        state = mean ? Mastery.classify(mean, params).to_s : "new"
        deltas = rows.filter_map { |r| r[:delta] }
        { id: topic_id, delta: deltas.empty? ? nil : (deltas.sum.fdiv(deltas.size)).round, pct: mean && (mean.clamp(0.0, 1.0) * 100).round, title: topic_titles[topic_id] || topic_id.to_s.humanize, state: state, level: Mastery::LEVEL.fetch(state.to_sym),
          rule_contexts: rows, _sort: [ STATE_ORDER.index(state), mean || 1.0, topic_titles.keys.index(topic_id) || 99 ] }
      end
      { generated_at: at.utc.iso8601, topics: topics.sort_by { |t| t[:_sort] }.map { |t| t.except(:_sort) } }
    end

    # Percentage points gained (+) or lost (-) since the baseline snapshot; nil when the rule was not practised then (it is new) or now.
    def delta_for(code, mastery, baseline)
      before = baseline && baseline[code]
      return nil unless mastery && before

      ((mastery - before) * 100).round
    end

    def rc_row(info, state, est, at, params, baseline = nil)
      mastery = state ? est.effective(info.code, at).clamp(0.0, 1.0) : nil
      cls = mastery ? Mastery.classify(mastery, params).to_s : "new"
      due_at = Scheduler.due_at(state, params)
      { code: info.code, title: info.title.to_s, cefr: info.cefr, state: cls, level: Mastery::LEVEL.fetch(cls.to_sym),
        mastery: mastery&.round(3), pct: mastery && (mastery * 100).round, delta: delta_for(info.code, mastery, baseline), attempts: state&.n.to_i, correct: state&.n_correct.to_i,
        due: state ? Scheduler.due?(state, at, params) : false, due_at: due_at&.utc&.iso8601 }
    end
  end
end
