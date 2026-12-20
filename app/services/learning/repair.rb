module Learning
  # Repair: a rule that does not get in is worked on inside the normal rounds, spaced over days, instead of a whole round of it
  # (Turbo, retired 2026-12-19). Owner, 2026-12-19: "what is even the goal of the turbo … what does your research say" -> "do that":
  #   - a whole round on one rule is massed practice: extra trials in one sitting add little a week later (Rohrer & Taylor 2006;
  #     Rohrer et al. 2005), and confusable forms (dir/dich) are learnt better interleaved than blocked (Brunmair & Richter 2019)
  #   - what does help: focusing on the one stuck point (focused corrective feedback, Sheen 2007; Ellis et al. 2008) with its cue
  #     said once, then practice spaced over days (successive relearning, Rawson & Dunlosky 2011)
  #
  #   which rule   in reach, at least Turbo::MIN_ATTEMPTS answers, effective mastery under Turbo::BELOW, enough sentences
  #   in a round   SLOTS positions of a normal round: the learner's missed words of the rule (Turbo.missed_word_exercise), the last one
  #                its look-alike (Turbo.contrast); the rest of the round is as usual
  #   when         the first day: up to FIRST_DAY_ROUNDS rounds; then one round on each of the days GAPS apart (1, 2, 4, 8 days)
  #   until        the rule's repair sentences were all right on RELEASE_DAYS different days in a row (then it leaves; it can come
  #                back later if it falls under the threshold again)
  #   the cue      the rule card's rule, once, above the first repair sentence of the rule (rounds/_repair_cue)
  module Repair
    SLOTS = [ 3, 6, 9 ].freeze
    FIRST_DAY_ROUNDS = 3
    GAPS = [ 1, 2, 4, 8 ].freeze
    RELEASE_DAYS = 2

    module_function

    # The rule-context code to repair in the round starting now, or nil.
    def pick(user, state, params, now: Time.current)
      return nil if state.placement?(params)

      est = state.estimator(params)
      stuck = state.states.filter_map do |code, st|
        info = state.catalog[code] or next
        next if st.n < Turbo::MIN_ATTEMPTS || !TargetPicker.in_reach?(info, est, params)

        eff = est.effective(code, state.now)
        [ code, eff ] if eff < Turbo::BELOW
      end
      stuck.sort_by(&:last).map(&:first).find { |code| Turbo.supply(code) >= Turbo::MIN_SUPPLY && due?(user, code, now) }
    end

    # The repair rounds of this rule so far: [started_at, session] oldest first.
    def history(user, code)
      user.learning_sessions.where.not(status: "abandoned").order(:started_at).select { |s| s.plan.is_a?(Hash) && s.plan["repair"] == code }
    end

    def due?(user, code, now)
      rounds = history(user, code)
      return true if rounds.empty?
      return false if released?(rounds)

      days = rounds.map { |s| s.started_at.to_date }.uniq
      today = now.to_date
      return rounds.count { |s| s.started_at.to_date == today } < FIRST_DAY_ROUNDS if days == [ today ]
      return false if days.last == today

      gap = GAPS[[ days.size - 1, GAPS.size - 1 ].min]
      today >= days.last + gap
    end

    # All repair sentences right on the last RELEASE_DAYS days that had repair rounds (the first day does not count: it is the learning).
    def released?(rounds)
      by_day = rounds.group_by { |s| s.started_at.to_date }
      return false if by_day.size <= RELEASE_DAYS

      by_day.keys.sort.last(RELEASE_DAYS).all? do |day|
        items = by_day[day].flat_map { |s| repair_items(s) }
        items.any? && items.all? { |i| i.attempt&.correct }
      end
    end

    def repair_items(session) = session.session_items.includes(:attempt).where(position: SLOTS).reject(&:status_replaced?)

    # The rule-context a repair position works on: the rule, the last slot its look-alike.
    def target_for(plan, position)
      return nil unless plan[:repair] && SLOTS.include?(position)

      position == SLOTS.last && plan[:repair_contrast] ? plan[:repair_contrast] : plan[:repair]
    end

    # The cue screen (owner, 2026-12-19: "it needs to be a full screen, not clickable away immediately; then the next related question,
    # and if that fails you show the text again; then move on"): before the first repair sentence of a repair round, and again after a
    # repair sentence answered wrong. Each time once (plan["cues"] holds the positions it was shown before).
    # Only in front of a sentence of the rule or its look-alike (owner, 2026-12-20: "the reminder bei vs ohne did not follow with a
    # related exercise"): the screen comes before the first such sentence of the round, and again before the next one after a miss.
    def cue_due?(session, item)
      plan = session.plan
      return false unless item && plan.is_a?(Hash) && plan["repair"] && item.status_served?
      return false if Array(plan["cues"]).include?(item.position)
      return false unless repair_item?(session, item)

      shown = Array(plan["cues"])
      return true if shown.empty?
      # twice a round at most: once before, once more after a miss, then the round moves on (owner, 2026-12-20: "I'm seeing this for
      # the 3rd time in a row")
      return false if shown.size >= 2

      prev = session.session_items.where("position < ?", item.position).order(position: :desc).includes(:attempt).find { |i| repair_item?(session, i) }
      prev&.attempt && !prev.attempt.correct && !shown.include?(prev.position + 1) && shown.max < item.position
    end

    def repair_item?(session, item)
      code = item.rule_context&.code or return false
      [ session.plan["repair"], session.plan["repair_contrast"] ].compact.include?(code)
    end

    # A sentence of the rule for a repair slot when the learner's missed words have none left: any active one not yet in the round.
    def any_exercise(session, code)
      rc = ::RuleContext.find_by(code: code) or return nil
      used = session.session_items.pluck(:exercise_id)
      ::Exercise.where(status: "active", primary_rule_context_id: rc.id).where.not(id: used).order(Arel.sql("RANDOM()")).first
    end

    def cue_shown!(session, item)
      session.update!(plan: session.plan.merge("cues" => (Array(session.plan["cues"]) | [ item.position ])))
    end

    # The screen's content, examples first and the rule after (owner, 2026-12-19: "too linguistic, start with the example, then the
    # theory, and give a counter-example where it works differently, to make it vivid"): the question in the learner's own forms
    # ("Sie oder Ihnen?"), a sentence of the rule, a sentence of its look-alike where the other form is right, then the rule.
    def cue_screen(session, cefr: "B1")
      code = session.plan["repair"]
      contrast = session.plan["repair_contrast"]
      this = example(session.user, code)
      other = contrast && example(session.user, contrast)
      # a noun-form rule (n-Deklination): the point is the noun's ending in every case, a case-vs-case question would mislead;
      # its rule card's basic rule, and the sentence as the example
      if code.to_s.start_with?("NOUN.")
        return { question: Turbo.title(code), title: Turbo.title(code), example: this&.first(3), counter: nil, rule: cue(code, cefr: "A2") || cue(code, cefr: cefr) }
      end
      forms = [ this, other ].compact.map { |_, answer, _| answer }.uniq
      { question: forms.size == 2 ? "#{forms[0]} oder #{forms[1]}?" : Turbo.title(code), title: Turbo.title(code),
        example: this&.first(3), counter: (other&.first(3) if forms.size == 2),
        rule: own_why(this, (other if forms.size == 2), code: code) || verb_why(code, this, contrast, (other if forms.size == 2)) || cue(code, cefr: cefr) }
    end

    # Each sentence's own reason (its stored explanation), so "Warum" explains these two sentences and not the whole topic (owner,
    # 2026-12-19: "einer Waffe oder eine Kaffeemaschine … the explanation doesn't match the example": the rule card spoke of
    # Wechselpräpositionen, the sentences were "suchen nach" and "bestellen")
    # Used only when every word the text quotes is in its own sentence (a generated sentence can carry a text written for its frame:
    # "Vertrag – von wem?" under "Die Rechnung des Kunden", owner 2026-12-20: "..."). Noun-form rules (n-Deklination, plural) take the
    # rule card: there the point is the noun's ending, not why the case.
    def own_why(this, other, code: nil)
      return nil if code.to_s.start_with?("NOUN.")

      pairs = [ this, other ].compact
      ok = pairs.all? do |e|
        text = e[4].to_s
        sentence = "#{e[0]} #{e[1]} #{e[2]}".downcase
        text.present? && text.scan(/„([^“]+)“/).flatten.all? { |q| q.split.all? { |w| sentence.include?(w.downcase[0, [ w.size - 2, 3 ].max]) } }
      end
      ok ? pairs.map { |e| e[4].to_s.strip }.uniq.join(" ") : nil
    end

    CASE_NAMES = { "AKK" => "Akkusativ", "DAT" => "Dativ", "NOM" => "Nominativ", "GEN" => "Genitiv" }.freeze

    # When both sentences hang on their verb, the verb is the reason, said plainly: "„hören“ will den Akkusativ: Sie. „raten“ will den
    # Dativ: Ihnen." (the rule card's text is about the whole pronoun table, not about this choice)
    def verb_why(code, this, contrast, other)
      return nil unless this && other && !code.to_s.include?(".REFL.") # reflexive: the Akkusativ object decides, not the verb (rule card)

      parts = [ [ code, this ], [ contrast, other ] ].map do |c, (_, answer, _, trigger, _)|
        verb = trigger.to_s[/\Averb:(?:sich_)?(.+)\z/, 1] or return nil
        kase = CASE_NAMES[c.to_s.split(".").find { |x| CASE_NAMES.key?(x) }] or return nil
        "„#{verb.tr("_", " ")}“ will den #{kase}: #{answer}."
      end
      parts.join(" ")
    end

    # A sentence of the rule with its answer: one the learner missed if there is one (their own word), else any.
    def example(user, code)
      rc = ::RuleContext.find_by(code: code) or return nil
      words = Turbo.missed_words(user, code)
      scope = ::Exercise.where(status: "active", primary_rule_context_id: rc.id)
      ex = scope.where(trigger_key: words.first).first if words.any?
      ex ||= scope.where(source: "seed").first || scope.first
      ex && [ ex.sentence_before.to_s, Array(ex.answers).first.to_s, ex.sentence_after.to_s, ex.trigger_key.to_s, ex.trigger_text_de.to_s ]
    end

    # The rule card's rule for the learner's level, e.g. "Manchmal steht „mir“ oder „dir“ … wenn im Satz schon ein Akkusativ steht."
    def cue(code, cefr: "B1")
      card = Grammar::Registry.current.rule_cards.card_for_rc(code) or return nil
      card.variant_for(cefr)&.then { |v| v.respond_to?(:rule_de) ? v.rule_de : v["rule_de"] }
    end
  end
end
