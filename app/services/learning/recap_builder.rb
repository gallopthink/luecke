module Learning
  # Recap payload of a session (docs/api-contract.md 2.5, AC-35/38): score, mistakes with rule cards, newly improved /
  # weakened rule-contexts, points, placement level once reliable and the "continue" pointer. Frozen into
  # `learning_sessions.recap` when the session completes; a partial recap is built on demand for abandoned sessions.
  module RecapBuilder
    module_function

    def build(session, params: Config.params, catalog: CatalogCache.fetch)
      user = session.user
      items = session.session_items.where.not(status: "replaced").includes(:attempt, :exercise, :rule_context).order(:position).to_a
      answered = items.select(&:attempt)
      correct = answered.count { |i| i.attempt.correct }
      of = session.status == "completed" ? session.size : answered.size
      mistakes = answered.reject { |i| i.attempt.correct }.map { |i| mistake(i) }
      missed_codes = mistakes.flat_map { |m| m[:rc_codes] }.uniq
      improved, weakened = movement(session, answered, user, params, catalog)
      perfect = session.status == "completed" && Celebration.perfect?(correct, session.size)

      {
        session: session_hash(session),
        correct: correct, of: of, points_earned: session.points_earned, perfect: perfect,
        placement: { level: user.public_level_estimate, reliable: user.placement_done? },
        message: message(perfect, correct, of, session),
        mistakes: mistakes,
        rule_cards: RuleCardRefs.for(missed_codes, level: user.level_estimate),
        improved: improved, weakened: weakened,
        continue: { method: "POST", path: "/api/v1/sessions" }
      }
    end

    def session_hash(session)
      { id: session.public_id, status: session.status, size: session.size, answered: session.answered_count, correct: session.correct_count,
        points_earned: session.points_earned, placement: session.placement, started_at: iso(session.started_at),
        completed_at: iso(session.completed_at) }
    end

    def mistake(item)
      attempt = item.attempt
      ex = item.exercise
      expected = attempt.matched_variant.presence || Array(ex.answers).first.to_s
      tagged = ExerciseRuleContext.where(exercise_id: ex.id).joins(:rule_context).pluck("rule_contexts.code")
      { item_id: item.public_id, position: item.position, sentence_before: ex.sentence_before, sentence_after: ex.sentence_after,
        full_sentence: full_sentence(ex, expected), given: attempt.raw_answer.to_s, expected: expected,
        rc_codes: tagged.presence || [ item.rule_context.code ], note: attempt.feedback&.dig("note", "text") }
    end

    def full_sentence(exercise, answer)
      after = exercise.sentence_after.to_s
      glue = after.empty? || after.match?(/\A[.,;:!?)]/) ? "" : " "
      "#{exercise.sentence_before} #{answer}#{glue}#{after}".squish
    end

    # Rule-contexts whose effective mastery moved by at least `improved_delta` during the session. The starting values
    # were stored in the plan when the session began (eff0); a rule-context first met in this session starts from its prior.
    def movement(session, answered, user, params, catalog)
      moves = moves(session, answered, user, params, catalog)
      return [ [], [] ] if moves.empty?

      delta = params.selector.improved_delta
      improved = moves.select { |_, d| d >= delta }.sort_by { |c, d| [ -d, c ] }.map(&:first)
      weakened = moves.select { |_, d| d <= -delta }.sort_by { |c, d| [ d, c ] }.map(&:first)
      [ improved, weakened ]
    end

    # { rc_code => change of the effective mastery during the session } for every rule-context the session touched.
    def moves(session, answered, user, params, catalog)
      moves_detail(session, answered, user, params, catalog).transform_values { |m| m[:after] - m[:before] }
    end

    # { rc_code => { before:, after: } } effective mastery (0..1) at the start and the end of the session.
    def moves_detail(session, answered, user, params, catalog)
      touched = AttemptRuleContext.where(attempt_id: answered.map { |i| i.attempt.id }).joins(:rule_context).distinct.pluck("rule_contexts.code")
      return {} if touched.empty?

      at = session.completed_at || session.last_activity_at || Time.current
      est = Estimator.new(catalog: catalog, states: MasteryStore.load(user), level: user.level_estimate, params: params)
      eff0 = Session.plan_of(session)[:eff0]
      touched.to_h do |code|
        before = eff0[code] || est.prior(code)
        [ code, { before: before, after: est.effective(code, at) } ]
      end
    end

    # The same for a finished session, for the recap screen (which shows only the biggest gain).
    def moves_for(session, params: Config.params, catalog: CatalogCache.fetch)
      answered = session.session_items.where.not(status: "replaced").includes(:attempt).order(:position).to_a.select(&:attempt)
      moves_detail(session, answered, session.user, params, catalog)
    end

    def message(perfect, correct, of, session)
      return I18n.t("learning.recap.perfect") if perfect
      return I18n.t("learning.recap.partial", correct: correct, answered: of) if session.status != "completed"

      I18n.t("learning.recap.done", correct: correct, of: of)
    end

    def iso(time) = time&.utc&.iso8601
  end
end
