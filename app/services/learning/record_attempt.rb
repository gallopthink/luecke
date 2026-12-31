module Learning
  # Records one graded answer and everything that follows from it, in ONE transaction (docs/02-architecture.md 3.2):
  # attempt + per-RC outcomes, mastery update, points event (+ topic rows), counters, session progress, level estimate,
  # and the frozen recap when the session just reached its last slot. Idempotent on (user, client_attempt_id).
  #
  #   RecordAttempt.call(item:, grading:, raw_answer:, client_attempt_id:, time_ms: nil, at: Time.current,
  #                      feedback_builder: DefaultFeedback) -> Result
  #
  # Callers normally go through Learning::Session.submit, which also checks the item and does the grading.
  class RecordAttempt
    Result = Data.define(:attempt, :item, :session, :user, :exercise, :grading, :deltas, :points, :progress, :session_complete, :replayed,
                         :feedback)

    def self.call(...) = new.call(...)

    def call(item:, grading:, raw_answer:, client_attempt_id:, time_ms: nil, at: Time.current, feedback_builder: DefaultFeedback,
             params: Config.params)
      existing = Attempt.find_by(user_id: item.user_id, client_attempt_id: client_attempt_id)
      return replay(existing, item) if existing

      # requires_new: inside Session.submit's outer transaction a unique-index violation must roll back to a savepoint,
      # otherwise the rescue below runs in an aborted transaction (500 on Postgres).
      ActiveRecord::Base.transaction(requires_new: true) do
        write(item, grading, raw_answer, client_attempt_id, time_ms, at, feedback_builder, params)
      end
    rescue ActiveRecord::RecordNotUnique
      # Two requests with the same client_attempt_id raced: the loser reports the winner's stored result.
      existing = Attempt.find_by(user_id: item.user_id, client_attempt_id: client_attempt_id)
      raise unless existing

      replay(existing, item)
    end

    private

    def write(item, grading, raw_answer, client_attempt_id, time_ms, at, feedback_builder, params)
      user = item.user
      session = item.learning_session
      exercise = item.exercise
      states = MasteryStore.load(user)

      attempt = Attempt.create!(user: user, exercise: exercise, session_item: item, client_attempt_id: client_attempt_id,
                                raw_answer: raw_answer.to_s.first(200), normalized_answer: grading.normalized.to_s.first(200),
                                verdict: grading.verdict, correct: grading.correct, matched_variant: grading.matched_variant.to_s.first(200).presence,
                                diagnosis: grading.diagnosis, time_ms: time_ms&.to_i&.clamp(0, 3_600_000), counts_for_mastery: true,
                                answered_at: at)
      rc_ids = RuleContext.where(code: grading.outcomes.map(&:rc_code)).pluck(:code, :id, :grammar_topic).to_h { |c, id, t| [ c, [ id, t ] ] }
      grading.outcomes.each do |o|
        AttemptRuleContext.create!(attempt: attempt, rule_context_id: rc_ids.fetch(o.rc_code).first, correct: o.correct, weight: o.weight)
      end

      deltas = MasteryStore.apply!(user, grading.outcomes, at: at, params: params, states: states)
      points = award_points(user, attempt, exercise, grading, raw_answer, rc_ids, at, params)
      bump_counters(user, session, exercise, grading.correct, points[:awarded], at)
      recorded, = user.admin? ? DebugLog.collect { track_word(user, exercise, grading, raw_answer, at) } : [ nil, track_word(user, exercise, grading, raw_answer, at) ]
      item.update!(status: "answered", answered_at: at)
      session.reload
      user.reload
      Placement.refresh!(user, states: states.merge(deltas.to_h { |d| [ d.rc_code, d.state ] }), at: at, params: params)

      complete = session.in_progress? && session.answered_count >= session.size
      finish_session(session, at) if complete
      result = Result.new(attempt: attempt, item: item, session: session, user: user.reload, exercise: exercise, grading: grading, deltas: deltas,
                          points: points.merge(session: session.points_earned, total: user.points_total),
                          progress: { answered: session.answered_count, of: session.size, correct: session.correct_count },
                          session_complete: session.completed?, replayed: false, feedback: nil)
      feedback = feedback_builder.call(result)
      feedback = feedback.merge("debug" => debug_info(exercise, grading, raw_answer, deltas, recorded)) if user.admin?
      attempt.update!(feedback: feedback)
      result.with(feedback: feedback)
    end

    # The owner's debug view of a sentence answer: how the answer was read (ErrorCause), the rule outcomes and their weights, the mastery
    # changes, and what word memory recorded (owner, 2026-12-13).
    def debug_info(exercise, grading, raw_answer, deltas, recorded)
      reading = grading.correct ? nil : ErrorCause.call(token_info: exercise.token_info, raw_answer: raw_answer, inflector: Grammar::Registry.current.inflector)
      {
        "exercise" => exercise.public_id, "frame" => exercise.try(:frame_id), "source" => exercise.source, "verdict" => grading.verdict,
        "causes" => Array(reading&.dig(:causes)).map { |c| c.transform_keys(&:to_s).transform_values { |v| v.is_a?(Symbol) ? v.to_s : v } },
        "outcomes" => grading.outcomes.map { |o| { "rc" => o.rc_code, "correct" => o.correct, "weight" => o.weight } },
        "mastery" => Array(deltas).map { |d| { "rc" => d.rc_code, "state" => d.state.to_h.slice(:score, :n_attempts, :due_at).transform_keys(&:to_s) } rescue d.rc_code },
        "recorded" => recorded
      }
    rescue StandardError => e
      { "error" => "#{e.class}: #{e.message}" }
    end

    # A preposition gap carries only its preposition's rule-context, but the learner also declines the article and the adjectives of its
    # phrase: "vor einer schwierigen Aufgabe" is three decisions, not one (owner, 2026-12-27: "just one Punkt wtf"). One base per word of
    # the phrase before its noun (preposition, article, adjectives), for a right answer.
    def phrase_decisions(breakdown, exercise, grading)
      return breakdown unless grading.correct && exercise.gap.is_a?(Hash) && exercise.gap["type"] == "prep"

      words = grading.matched_variant.to_s.split.size
      factor = [ words - 1, 1 ].max
      return breakdown if factor == 1

      base = breakdown[:base] * factor
      breakdown.merge(base: base, awarded: base + breakdown[:bonus].to_i)
    end

    def award_points(user, attempt, exercise, grading, raw_answer, rc_ids, at, params)
      typed_eszett = %w[correct correct_typo].include?(grading.verdict) &&
                     Points.eszett_typed?(typed: raw_answer, expected: grading.matched_variant)
      breakdown = Points.breakdown(correct: grading.correct, band: exercise.points_band, eszett_typed: typed_eszett,
                                   eszett_bonus: params.points.eszett_bonus, outcomes: grading.outcomes, cefr_of: Points.cefr_lookup(CatalogCache.fetch))
      breakdown = partial_for_wrong(breakdown, grading) unless grading.correct
      breakdown = phrase_decisions(breakdown, exercise, grading)
      return breakdown if breakdown[:awarded].zero?

      event = PointsEvent.create!(user: user, attempt: attempt, points: breakdown[:awarded], base_points: breakdown[:base],
                                  band: exercise.points_band, week_key: Leaderboards::Period.week_key(at), occurred_at: at)
      rc_ids.values.map(&:last).uniq.each do |topic|
        PointsEventTopic.create!(points_event: event, user: user, grammar_topic: topic, week_key: event.week_key,
                                 points: breakdown[:awarded], occurred_at: at)
      end
      Leaderboards::Query.invalidate!
      breakdown
    end

    # A wrong answer earns its right skills, but never the whole sentence: when the mistake sits on a word no skill of the sentence covers
    # ("einer Minuten": the article skill was right, the noun has none) it earned full points, so 8 of 10 right filled the points bar
    # (owner, 2026-12-07: "how can I get all the points if I got two answers wrong?"). The skill points are scaled by the share of
    # right words.
    def partial_for_wrong(breakdown, grading)
      slots = Array(grading.diagnosis.to_h.deep_symbolize_keys[:slot_outcomes])
      return breakdown if slots.empty?

      share = slots.count { |o| o[:correct] }.fdiv(slots.size)
      base = (breakdown[:base] * share).floor
      breakdown.merge(base: base, awarded: base)
    end

    # Per-word memory: how this learner does with this head word, whatever the rule (cosmetic for the attempt: never breaks it).
    # For an n-Deklination exercise the word is judged by its own rule-context (did the learner get the -n/-en right?), not by the whole
    # answer: a wrong article must not count against the noun.
    def track_word(user, exercise, grading, raw_answer, at)
      # WHY the answer was wrong, word by word (Learning::ErrorCause: the matrix of likely causes); each memory counts only its own cause
      reading = grading.correct ? nil : ErrorCause.call(token_info: exercise.token_info, raw_answer: raw_answer, inflector: Grammar::Registry.current.inflector)
      cause = reading && ErrorCause.memory(reading)
      ndecl = grading.outcomes.select { |o| o.rc_code.start_with?("NOUN.NDECL.") }
      correct = grading.correct || (ndecl.any? ? !cause[:ndecl] : !cause[:noun])
      WordTracker.record!(user, exercise.head_lemma, correct, at: at)
      # gender: a right answer counts when its article shows the gender (Learning::GenderCheck); a wrong one when the cause is gender, or
      # maybe-gender ("diese Chef": dropped ending or feminine?) for a noun whose gender is not yet settled (streak under 2)
      if grading.correct
        gender = GenderCheck.verdict(token_info: exercise.token_info, raw_answer: raw_answer, correct: true, paradigms: Grammar::Registry.current.paradigms)
        WordTracker.record!(user, exercise.head_lemma, true, at: at, kind: "gender") if gender == :ok
      elsif cause[:gender]
        WordTracker.record!(user, exercise.head_lemma, false, at: at, kind: "gender")
      elsif cause[:maybe_gender]
        # gender or a dropped ending? one gender card next settles it (Learning::GenderProbe); without a card, a noun whose gender is not
        # settled yet (right twice in a row) counts it as a gender miss
        unless GenderProbe.create!(user, exercise.head_lemma, at: at)
          stat = WordStat.find_by(user_id: user.id, kind: "gender", lemma: exercise.head_lemma.to_s.first(80))
          WordTracker.record!(user, exercise.head_lemma, false, at: at, kind: "gender") if stat&.streak.to_i < 2
        end
      end
      # the plural of the noun: only a plural formed wrongly or a singular for a plural counts against it
      plural = grading.outcomes.select { |o| o.rc_code.start_with?("NOUN.PL.") }
      WordTracker.record!(user, exercise.head_lemma, grading.correct || !cause[:plural], at: at, kind: "plural") if plural.any?
      # the adjective ending, per sentence (Learning::AdjCards): a miss makes it a drill card; later answers update it
      adj = grading.outcomes.select { |o| o.rc_code.start_with?("ADJ.") }
      if adj.any? && (slot = AdjCards.adj_slot(exercise))
        key = AdjCards.key(exercise, slot)
        ok = adj.all?(&:correct)
        WordTracker.record!(user, key, ok, at: at, kind: "adj") if !ok || WordStat.exists?(user_id: user.id, kind: "adj", lemma: key)
        track_pair(user, exercise, slot, ok, reading, at)
        track_strong_copy(user, exercise, slot, raw_answer, at) unless ok
      end
      track_case_word(user, exercise, grading, raw_answer, at)
    rescue StandardError => e
      Rails.logger.warn("track_word failed: #{e.class}: #{e.message}")
    end

    # The verb / preposition the case depends on ("verb:begleiten", "prep:mit"): every sentence answer counts for its word memory, by the
    # same rules as WordTracker.backfill_case!. Only that backfill fed it, once, so "begleiten" missed four times in sentences since 12-18
    # stayed "settled" and never came back in the quiz (owner, 2026-12-31: Akk/Dat of some verbs "don't seem to stick").
    def track_case_word(user, exercise, grading, raw_answer, at)
      kind, lemma = exercise.trigger_key.to_s.split(":", 2)
      return unless %w[verb prep].include?(kind) && lemma.present? && CaseWords.find(kind, lemma)

      inflector = Grammar::Registry.current.inflector
      token_info = exercise.token_info.is_a?(String) ? JSON.parse(exercise.token_info) : exercise.token_info
      if grading.correct
        gap = exercise.gap.is_a?(String) ? JSON.parse(exercise.gap) : exercise.gap
        return if Content::CaseEvidence.ambiguous?(gap, inflector) # right in another case too: says nothing about the word
      elsif !CaseSlip.case_error?(nil, token_info, raw_answer: raw_answer, inflector: inflector)
        return # a form slip (ihr for ihnen, es for ihn), not the verb's case
      end
      WordTracker.record!(user, lemma, grading.correct, at: at, kind: kind)
    end

    # "ein müde Mann" in a sentence: the ending of the look-alike article type (Learning::ContrastCards) counts against the pair, so the
    # quiz brings the two side by side; a right ending of a cell whose pair is in practice counts for it.
    def track_pair(user, exercise, slot, ok, reading, at)
      f = Array(Array(exercise.token_info)[slot]&.dig("facets")).first or return
      pair = ContrastCards.key_for(f["decl"], f["case"], f["gn"]) or return
      if ok
        WordTracker.record!(user, pair, true, at: at, kind: "adj") if WordStat.exists?(user_id: user.id, kind: "adj", lemma: pair)
      elsif Array(reading&.dig(:causes)).any? { |c| c[:slot] == slot && c[:cause] == :declension }
        WordTracker.record!(user, pair, false, at: at, kind: "adj")
      end
    end

    # "ein neuem": the no-article ending after an article (AdjCards.strong_copy_key): that case with and without article comes in the quiz
    def track_strong_copy(user, exercise, slot, raw_answer, at)
      t = Array(exercise.token_info)[slot] or return
      f = Array(t["facets"]).first or return
      form = t["form"].to_s
      stem = form.delete_suffix(Grammar::Registry.current.paradigms.adj_ending(f["decl"], f["case"], f["gn"]).to_s)
      given = raw_answer.to_s.split[slot].to_s
      return unless given.downcase.start_with?(stem.downcase) && !given.casecmp?(form)

      key = AdjCards.strong_copy_key(f["decl"], f["case"], f["gn"], given[stem.size..].to_s.downcase) or return
      WordTracker.record!(user, key, false, at: at, kind: "adj")
    end

    # The plural itself was right and only the Dativ-Plural -n is missing ("mit schwarzen Haare"): not a plural mistake for the word memory
    # (owner, 2026-12-03: "could it be you mix up the error with plural?").
    def noun_right?(grading)
      errors = Array(grading.diagnosis.to_h.deep_stringify_keys["errors"])
      errors.any? && errors.none? { |e| e["role"].to_s == "noun" }
    end

    def self.plural_form_right?(exercise, raw_answer)
      info = Array(exercise.token_info)
      slot = info.index { |t| t["role"] == "noun" && Array(t["facets"]).any? { |f| f["phenomenon"] == "dat_pl_n" } } or return false
      expected = (info[slot]["form"].presence || Array(exercise.answers).first.to_s.split[slot]).to_s
      given = raw_answer.to_s.split[slot].to_s
      expected.end_with?("n") && given.casecmp?(expected.chop)
    end

    def bump_counters(user, session, exercise, correct, points, at)
      gain = correct ? 1 : 0
      User.update_counters(user.id, attempts_count: 1, correct_count: gain, points_total: points)
      LearningSession.update_counters(session.id, answered_count: 1, correct_count: gain, points_earned: points)
      LearningSession.where(id: session.id).update_all(last_activity_at: at)
      Exercise.update_counters(exercise.id, answered_count: 1, correct_count: gain)
    end

    def finish_session(session, at)
      session.update!(status: "completed", completed_at: at, last_activity_at: at)
      session.update!(recap: RecapBuilder.build(session.reload))
    end

    def replay(attempt, item)
      raise AppError.validation({ client_attempt_id: [ I18n.t("errors.api.already_answered") ] }) if attempt.session_item_id != item.id

      session = item.learning_session
      Result.new(attempt: attempt, item: item, session: session, user: item.user, exercise: item.exercise, grading: nil, deltas: [], points: {},
                 progress: { answered: session.answered_count, of: session.size, correct: session.correct_count },
                 session_complete: session.completed?, replayed: true, feedback: (attempt.feedback || {}).merge("replayed" => true))
    end
  end
end
