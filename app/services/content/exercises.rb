module Content
  # The one entry point the controllers and the Learning services use to talk to the content engine (integration pass).
  #
  #   Content::Exercises.serve(exercise, chip_order: item.chip_order)   -> Hash   item payload (api-contract 2.2 "exercise")
  #   Content::Exercises.check(exercise, answer, learner_level: "A2")   -> Checked verdict, diagnosis, points inputs, note, rule cards
  #   Content::Exercises.grade(exercise:, typed:)                       -> Learning::Grading (for Learning::Session.submit grader:)
  #   Content::Exercises.feedback(result)                               -> Hash   feedback_builder for Learning::RecordAttempt
  #
  # Answer keys come from the stored `answers`/`token_info` (computed by the Inflector at insert time, ADR-8), never from the LLM.
  module Exercises
    # points_inputs: what Learning::Points needs ({correct:, band:, eszett_typed:}); the points themselves are Learning's business.
    Checked = Struct.new(:verdict, :diagnosis, :note, :rule_cards, :points_inputs, :hint, :spelling_note, :recordable, keyword_init: true) do
      def result = verdict.result
      def correct? = verdict.correct?
      def blank? = verdict.blank?
      def show_rule_cards? = !correct?
    end

    UMLAUT = /[äöüßÄÖÜ]/

    module_function

    # Payload of a served exercise. Chips are base forms; the order is the persisted session-item order when given, else scrambled
    # deterministically from `seed` (default: the exercise id). It never equals the answer order for 2+ distinct chips (AC-1, section 3.3).
    def serve(exercise, chip_order: nil, seed: nil)
      chips = Array(chip_order).presence || ChipScrambler.scramble(Array(exercise.chips), seed: seed || exercise.id, answer_order: Array(exercise.chips))
      {
        id: exercise.public_id, sentence_before: exercise.sentence_before, sentence_after: exercise.sentence_after.to_s, gap_marker: "___",
        chips: chips, cefr: exercise.cefr, tier: exercise.tier, has_umlaut: umlaut?(exercise), domain: exercise.domain, register: exercise.register
      }.tap { |h| (label = number_label(exercise)) && h[:number_label] = label }
        .tap { |h| (label = register_label(exercise)) && h[:register_label] = label }
        .tap { |h| h[:needs_prep] = true if exercise.gap["type"] == "prep" } # the preposition has no chip: the view shows an empty slot for it
        .tap { |h| (hint = prep_hint(exercise)) && h[:prep_hint] = hint }
        .tap { |h| h[:gap_words] = Array(exercise.answers).first.to_s.split.size.clamp(1, 12) } # one box per word, all the same width
        .tap { |h| given_noun!(h, exercise) }
    end

    # Case is practised on the article and the adjective, not on the plural of the noun (owner, 2026-12-19: "it's just too hard to
    # teach the case while also teaching every plural ending … just train the case on the determiner and adjective" -> "yes"): in a
    # plural noun phrase whose rule is the article or adjective ending, the noun stands ready after the gap ("___ Sätze") and the
    # learner types the rest. Not in the Dativ plural: its -n is a case ending ("mit kurzen Sätzen"). Not when the rule is the noun's own
    # form (plural, n-Deklination). The answer is completed with the noun before grading (full_answer), so everything after sees the
    # whole phrase.
    GIVEN_NOUN_RULES = /\A(ART|ADJ|DET|POSS|NEG|QUANT)\./

    def given_noun(exercise)
      gap = exercise.gap
      return nil unless gap.is_a?(Hash) && gap["type"] == "np" && gap["number"] == "pl" && gap["case"] != "dat"
      return nil unless exercise.primary_rule_context&.code.to_s.match?(GIVEN_NOUN_RULES)

      info = Array(exercise.token_info)
      return nil unless info.last&.dig("role") == "noun" && info.size >= 2

      noun = Array(exercise.answers).first.to_s.split.last
      noun if noun.present? && Array(exercise.answers).all? { |a| a.to_s.split.last == noun }
    end

    def given_noun!(payload, exercise)
      noun = given_noun(exercise) or return
      after = payload[:sentence_after].to_s
      payload[:sentence_after] = " #{noun}#{after.match?(/\A[[:alpha:]]/) ? " " : ""}#{after}"
      payload[:gap_words] = [ payload[:gap_words].to_i - 1, 1 ].max
      lemma = Array(exercise.token_info).last["lemma"]
      payload[:chips] = payload[:chips].reject { |c| c == lemma || c == noun }
      payload[:noun_given] = noun
    end

    # The learner's answer with the given noun added, unless they typed it anyway.
    def full_answer(exercise, typed)
      noun = given_noun(exercise) or return typed
      words = typed.to_s.split
      return typed if words.last.to_s.casecmp?(noun)

      "#{typed.to_s.strip} #{noun}"
    end

    # What the missing preposition phrase is about, for a hint in the learner's own language: the question it answers and its noun
    # ("Ist das Saft ___?" -> where from? / shop). Without it the sentence often allows several meanings (owner, 2026-12-19: "I couldn't
    # tell the meaning of the sentence from the gap, I didn't know which preposition was expected even in English").
    def prep_hint(exercise)
      gap = exercise.gap
      return unless gap["type"] == "prep" && (PrepHint::QUESTIONS.key?(gap["kind"].to_s) || gap["kind"].to_s.start_with?("fest_"))

      noun = Array(exercise.answers).first.to_s.split.last.to_s
      { kind: gap["kind"].to_s, noun: noun[0] == noun[0]&.upcase ? noun : nil, prep: Array(exercise.answers).first.to_s.split.first.to_s.downcase }
    end

    REGISTER_LABELS = { "formal" => "formal", "2sg" => "informal", "2pl" => "informal", "3sg_f" => "third", "3pl" => "third" }.freeze

    # Formal/informal address is invisible in the chip ("sie" vs "Sie"), so pronoun gaps name it.
    def register_label(exercise)
      return unless exercise.gap["type"] == "pron"

      REGISTER_LABELS[exercise.gap["person"]]
    end

    # Noun-phrase gaps name their number (Singular/Plural) so a hidden plural is never a surprise; corpus sentences cannot force it from the text.
    def number_label(exercise)
      gap = exercise.gap
      return pronoun_number(gap) if gap["type"] == "pron"

      gap["type"] == "np" || exercise.source == "corpus" ? gap["number"] : nil
    end

    # The chip "sie" is both "sie" (Singular, she) and "sie" (Plural, they); in the Dativ and the Genitiv the forms differ (ihr / ihnen,
    # ihrer / ihrer), so the gap says which one is meant ("Niemand hat nach ___ gefragt." could be ihr or ihnen — owner, 2026-12-03).
    def pronoun_number(gap)
      return nil unless gap["pron_type"] == "personal" && %w[dat gen].include?(gap["case"])

      { "3pl" => "pl", "3sg_f" => "sg" }[gap["person"]]
    end

    def umlaut?(exercise) = Array(exercise.answers).any? { |a| a.to_s.match?(UMLAUT) }

    def check(exercise, answer, learner_level: "A2", registry: Grammar::Registry.current)
      inflector = registry.inflector
      verdict = AnswerChecker.new(inflector).check(typed: answer, variants: exercise.answers, token_info: exercise.token_info,
                                                   sentence_before: exercise.sentence_before, sentence_after: exercise.sentence_after)
      diagnosis = verdict.result == :incorrect ? Diagnosis.call(verdict, exercise.token_info, inflector) : { slot_outcomes: [], errors: [], attributable: true }
      note = FeedbackNote.call(verdict: verdict, diagnosis: diagnosis, exercise: exercise, learner_level: learner_level, registry: registry) unless verdict.blank?
      Checked.new(
        verdict: verdict, diagnosis: diagnosis, note: note, rule_cards: rule_cards(exercise, learner_level, registry: registry),
        points_inputs: { correct: verdict.correct?, band: exercise.points_band,
                         eszett_typed: %i[correct correct_typo].include?(verdict.result) && Learning::Points.eszett_typed?(typed: answer, expected: verdict.matched_variant) },
        hint: verdict.hint, spelling_note: verdict.spelling_note, recordable: !verdict.blank? && !verdict.format_error?
      )
    end

    # Rule-card references for the exercise's rule-contexts (api-contract 2.4 `rule_cards`), reviewed text variant by the learner's level.
    def rule_cards(exercise, level = "A2", registry: Grammar::Registry.current)
      codes = exercise.exercise_rule_contexts.includes(:rule_context).sort_by { |e| e.role == "primary" ? 0 : 1 }.map { |e| e.rule_context.code }
      refs_for(codes, level, registry: registry)
    end

    def refs_for(codes, level = "A2", registry: Grammar::Registry.current)
      Array(codes).filter_map do |code|
        card = registry.rule_cards.card_for_rc(code) or next
        { rc_code: code, card_id: card.id, slug: card.id, title: card.title_de, summary: summary(card, level), reviewed: card.reviewed?,
          url: "/regeln/#{card.id}", api_url: "/api/v1/rule_cards/#{card.id}" }
      end.uniq { |r| r[:card_id] }
    end

    # The government card ("Warum dieser Kasus?") for an exercise: chosen by its trigger (kind:id in trigger_key) and the case of its gap.
    def government_card(exercise, registry: Grammar::Registry.current)
      kind, id = exercise.trigger_key.to_s.split(":", 2)
      return nil if kind.blank? || id.blank?
      # "Das Verb entscheidet über den Kasus" does not explain a genitive attribute (the noun before it does); its own trigger line and the genitive article card do.
      return nil if kind == "construction" && id == "genitivattribut"
      return nil if kind == "construction" && id.to_s.start_with?("werden_") # a verb form has no case to explain

      card_id = registry.government.card_id_for(kind: kind, id: id, kase: exercise.gap.is_a?(Hash) ? exercise.gap["case"] : nil)
      card_id && registry.rule_cards.find(card_id)
    end

    # { trigger: {kind, id, text}|nil, government_card: GovernmentCardRef|nil } for a failed answer.
    def why_case(exercise, level = "A2", registry: Grammar::Registry.current)
      kind, id = exercise.trigger_key.to_s.split(":", 2)
      text = exercise.trigger_text_de.presence
      card = government_card(exercise, registry: registry)
      { "trigger" => (text ? { "kind" => kind, "id" => id, "text" => text } : nil),
        "government_card" => (card && { "card_id" => card.id, "slug" => card.id, "title" => card.title_de, "summary" => summary(card, level),
                                        "reviewed" => card.reviewed?, "url" => "/regeln/#{card.id}", "api_url" => "/api/v1/rule_cards/#{card.id}" }) }
    end

    CASE_ROLES = %w[det adj pron].freeze

    # True when the answer itself shows the case was right, so "Warum dieser Kasus?" would explain nothing: every error is a gender slip
    # (:gn, the typed form already has the right case) or a slip on the noun itself (plural, Dativ-Plural -n), and for noun slips another word
    # of the answer that carries the case (article, adjective, pronoun) is right ("mit schwarzen Haare": "schwarzen" is Dativ, only the plural -n is missing).
    def case_was_right?(diagnosis, exercise)
      errors = Array(diagnosis && diagnosis[:errors])
      return false if errors.empty? || !diagnosis[:attributable]
      return true if errors.all? { |e| e[:kind].to_sym == :gn }
      return false unless errors.all? { |e| e[:kind].to_sym == :gn || e[:kind].to_sym == :plural_form || e[:role].to_s == "noun" }

      info = Array(exercise.token_info).map { |i| i.to_h.transform_keys(&:to_s) }
      diagnosis[:slot_outcomes].any? { |o| o[:correct] && CASE_ROLES.include?(info.dig(o[:slot], "role").to_s) }
    end

    def summary(card, level)
      card.variant_for(level)["rule_de"].to_s.split(/(?<=[.!?])\s/).first.to_s
    end

    def grade(exercise:, typed:) = grader.grade(exercise: exercise, typed: typed)

    # Pass as `grader:` to Learning::Session.submit.
    def grader = Learning::ContentGrader.new

    # Feedback body (api-contract 2.4): Learning's default shape with the German note and the reviewed rule cards filled in.
    # Re-runs the (pure, cheap) check on the stored raw answer so the note sees the full verdict and diagnosis.
    def feedback(result, registry: Grammar::Registry.current)
      body = Learning::DefaultFeedback.call(result)
      return body unless result.grading && result.attempt

      level = result.user.try(:level_estimate).presence || "A2"
      checked = check(result.exercise, result.attempt.raw_answer, learner_level: level, registry: registry)
      cards = refs_for(result.grading.outcomes.map(&:rc_code), level, registry: registry).map(&:stringify_keys)
      note = checked.note
      body = body.merge(why_case(result.exercise, level, registry: registry)) unless result.grading.correct || case_was_right?(checked.diagnosis, result.exercise)
      explanations = (!result.grading.correct && note ? Array(note.explanations).map { |e| e.to_h.stringify_keys } : [])
      body.merge("explanations" => explanations, "note" => (note && !result.grading.correct ? { "text" => note.text, "source" => note.source == :llm ? "llm" : "template", "error_pattern" => note.error_pattern } : nil),
                 "rule_cards" => cards.presence || body["rule_cards"])
    end
  end
end
