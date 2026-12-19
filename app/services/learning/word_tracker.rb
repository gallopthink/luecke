module Learning
  # Writes the per-word memory (WordStat rows, rules in WordMemory). Called for every typed answer (head word of the sentence) and for every
  # card of a word drill, so "always trips on this one word" is known whatever the rule.
  module WordTracker
    module_function

    def record!(user, lemma, correct, at: Time.current, kind: "word")
      lemma = lemma.to_s.strip.first(80)
      return if lemma.empty?

      tries = 0
      begin
        tries += 1
        # a savepoint, so a race on the unique (user, lemma) row can never abort the caller's transaction
        WordStat.transaction(requires_new: true) do
          stat = WordStat.find_or_initialize_by(user_id: user.id, lemma: lemma, kind: kind)
          stat.assign_attributes(WordMemory.update(stat.persisted? ? stat : nil, correct: correct, on: at.to_date, at: at, kind: kind))
          stat.save!
          DebugLog.note("kind" => kind, "lemma" => lemma, "ok" => correct, "after" => DebugLog.stat_line(stat, at))
        end
      rescue ActiveRecord::RecordNotUnique
        retry if tries < 2
      end
    end

    # A miss relearned inside the quiz (its repeat answered right): nothing about the answer changes, only when the word may be asked again
    # (WordMemory.relearned_due). Ignored for a word whose last answer is right (a check card after a first-try success).
    def relearned!(user, lemma, at: Time.current, kind: "word")
      stat = WordStat.find_by(user_id: user.id, lemma: lemma.to_s.strip.first(80), kind: kind) or return
      return unless stat.last_result == false

      stat.update_columns(due_at: WordMemory.relearned_due(stat, at), updated_at: at)
      DebugLog.note("kind" => kind, "lemma" => stat.lemma, "relearned" => true, "after" => DebugLog.stat_line(stat, at))
    end

    # The gender memory from the attempts made before it existed (once per learner, only while they have none): every typed answer on a noun
    # phrase whose article shows the gender counts, a right answer as right, an article of another gender as wrong (Learning::GenderCheck).
    def backfill_gender!(user, paradigms: Grammar::Registry.current.paradigms)
      return if WordStat.where(user_id: user.id, kind: "gender").exists?

      rows = Attempt.where(user_id: user.id, counts_for_mastery: true).joins(:exercise)
                    .order(:answered_at, :id).pluck("exercises.head_lemma", "exercises.token_info", :raw_answer, :correct, :answered_at)
      states = {}
      rows.each do |lemma, token_info, raw, correct, at|
        next if lemma.blank?

        verdict = GenderCheck.verdict(token_info: token_info, raw_answer: raw, correct: correct, paradigms: paradigms) or next
        stat = (states[lemma] ||= WordStat.new(user_id: user.id, lemma: lemma.first(80), kind: "gender"))
        stat.assign_attributes(WordMemory.update(stat, correct: verdict == :ok, on: at.to_date, at: at))
      end
      states.each_value(&:save!)
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    # The verb / preposition memory from the attempts made before it existed (once per learner and kind, only while there is none): every
    # answer on an exercise triggered by that word ("verb:helfen", "prep:mit") counts, the word being what the case depends on.
    def backfill_case!(user, kind)
      return if WordStat.where(user_id: user.id, kind: kind).exists?

      rows = Attempt.where(user_id: user.id, counts_for_mastery: true).joins(:exercise)
                    .where("exercises.trigger_key LIKE ?", "#{kind}:%")
                    .order(:answered_at, :id).pluck("exercises.trigger_key", :correct, :answered_at, "exercises.gap", :diagnosis, "exercises.token_info", :raw_answer)
      states = {}
      inflector = Grammar::Registry.current.inflector
      rows.each do |key, correct, at, gap, diagnosis, token_info, raw|
        lemma = key.to_s.split(":", 2).last
        next if lemma.blank? || CaseWords.find(kind, lemma).nil?
        # a wrong answer whose case was right (plural, gender, an ending) is no mistake of the verb / preposition (Learning::CaseSlip)
        next if !correct && !CaseSlip.case_error?(diagnosis, token_info.is_a?(String) ? JSON.parse(token_info) : token_info, raw_answer: raw, inflector: inflector)
        # a right answer that is right in another case too ("gegenüber der Kollegin") says nothing about the word's case
        next if correct && Content::CaseEvidence.ambiguous?(gap.is_a?(String) ? JSON.parse(gap) : gap, inflector)

        stat = (states[lemma] ||= WordStat.new(user_id: user.id, lemma: lemma.first(80), kind: kind))
        stat.assign_attributes(WordMemory.update(stat, correct: correct, on: at.to_date, at: at))
      end
      states.each_value(&:save!)
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    # The plural memory from the attempts made before it existed (once per learner, only while there is none): every answer tagged with a
    # plural rule-context (NOUN.PL.*) counts for its head noun, judged by that rule-context alone.
    def backfill_plural!(user)
      return if WordStat.where(user_id: user.id, kind: "plural").exists?

      rows = AttemptRuleContext.joins(:rule_context, attempt: :exercise)
                               .where(attempts: { user_id: user.id, counts_for_mastery: true })
                               .where("rule_contexts.code LIKE 'NOUN.PL.%'")
                               .order("attempts.answered_at", "attempts.id")
                               .pluck("exercises.head_lemma", "attempt_rule_contexts.correct", "attempts.answered_at")
      states = {}
      rows.each do |lemma, correct, at|
        next if lemma.blank?

        stat = (states[lemma] ||= WordStat.new(user_id: user.id, lemma: lemma.first(80), kind: "plural"))
        stat.assign_attributes(WordMemory.update(stat, correct: correct, on: at.to_date, at: at))
      end
      states.each_value(&:save!)
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    # Adjective endings: every ADJ.* outcome of the learner's history, per sentence (AdjCards key), for sentences missed at least once.
    def backfill_adj!(user)
      return if WordStat.where(user_id: user.id, kind: "adj").exists?

      rows = AttemptRuleContext.joins(:rule_context, attempt: :exercise)
                               .where(attempts: { user_id: user.id, counts_for_mastery: true })
                               .where("rule_contexts.code LIKE 'ADJ.%'")
                               .order("attempts.answered_at", "attempts.id")
                               .pluck("exercises.id", "attempt_rule_contexts.correct", "attempts.answered_at")
      missed = rows.reject { |_, ok, _| ok }.map(&:first).to_set
      exercises = Exercise.where(id: missed.to_a).index_by(&:id)
      states = {}
      rows.each do |id, correct, at|
        ex = exercises[id] or next
        slot = AdjCards.adj_slot(ex) or next
        key = AdjCards.key(ex, slot)
        stat = (states[key] ||= WordStat.new(user_id: user.id, lemma: key, kind: "adj"))
        stat.assign_attributes(WordMemory.update(stat, correct: correct, on: at.to_date, at: at))
      end
      states.each_value(&:save!)
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    def stats_for(user, kind: "word") = WordStat.where(user_id: user.id, kind: kind).index_by(&:lemma)

    def learned_count(stats, words = NDeclWords.all) = words.count { |w| WordMemory.learned?(stats[w.lemma]) }
  end
end
