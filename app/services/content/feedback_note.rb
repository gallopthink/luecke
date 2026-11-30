module Content
  # German diagnosis note (docs/02-architecture.md 6.8). Template based and deterministic: the first error_patterns entry of the rule card that
  # owns the first wrong slot wins; otherwise a generic template chosen by the facet difference; a mandatory fallback never raises.
  #
  #   Content::FeedbackNote.call(verdict:, diagnosis:, exercise:, learner_level: "A2") -> Note
  class FeedbackNote
    Note = Struct.new(:text, :source, :error_pattern, :cause_de, :slot, :kind, :card_refs, :explanations, keyword_init: true) do
      def to_h = { text: text, source: source, error_pattern: error_pattern, cause_de: cause_de, slot: slot, kind: kind, card_refs: card_refs,
                   explanations: Array(explanations).map(&:to_h) }
    end

    ROLE_PRIORITY = { "verb" => 0, "det" => 0, "adj" => 1, "noun" => 2, "pron" => 3 }.freeze
    ROLE_WORD_CLASS = { "verb" => "verb", "det" => "art", "adj" => "adj", "noun" => "noun", "pron" => "pron" }.freeze
    TYPED_SET = %w[singular plural_without_dat_n gen_without_s ndecl_unchanged plural_without_umlaut bare_adjective].freeze

    def self.call(**kw) = new(**kw).call

    def initialize(verdict:, diagnosis:, exercise:, learner_level: "A2", slots_by_rc: nil, rc_cards: nil, registry: Grammar::Registry.current)
      @verdict = verdict
      @diagnosis = diagnosis
      @exercise = exercise
      @level = learner_level
      @registry = registry
      @slots_by_rc = slots_by_rc || (begin; derive_slots(exercise); rescue StandardError; {}; end)
      @rc_cards = rc_cards
    end

    def call
      return correct_note if @verdict.correct?

      incorrect_note
    rescue StandardError => e
      Rails.logger.warn("feedback note fell back: #{e.class}: #{e.message}") if defined?(Rails)
      fallback_note
    end

    private

    def t(key, **vals) = I18n.t("notes.#{key}", **vals)

    def correct_note
      case @verdict.result
      when :correct_typo then note(t("correct.typo", expected: @verdict.matched_variant), :confirmation)
      when :correct_transliterated then note(t("correct.transliterated", expected: @verdict.matched_variant), :confirmation)
      else note(t("correct.plain"), :confirmation)
      end
    end

    def incorrect_note
      expected_text = expected_answer
      unless @diagnosis[:attributable]
        key = @verdict.diff_kind == :order ? "generic.word_order" : "generic.word_count"
        return note(t(key, expected: expected_text), :generic, kind: @verdict.diff_kind)
      end

      errors = @diagnosis[:errors].sort_by { |e| [ ROLE_PRIORITY.fetch(e[:role].to_s, 9), e[:slot] ] }
      first = errors.first or return fallback_note
      text, pattern = pattern_text(first) || [ generic_text(first), nil ]
      text = [ text, *errors.drop(1).first(1).map { |e| t("generic.also_wrong", given: e[:given]) } ].join(" ")
      note(text, pattern ? :pattern : :generic, error_pattern: pattern&.id, cause_de: pattern&.cause_de, slot: first[:slot], kind: first[:kind],
                explanations: word_explanations)
    end

    # One explanation per wrong word, in sentence order (Content::WordExplainer). Never raises; a failure leaves the list empty and the note stands.
    def word_explanations
      return [] if @exercise.gap.is_a?(Hash) && @exercise.gap["type"] == "order" # word order: no single word is wrong, the order is
      WordExplainer.call(exercise: @exercise, errors: @diagnosis[:errors], learner_level: @level, registry: @registry)
    rescue StandardError => e
      Rails.logger.warn("word explanations failed: #{e.class}: #{e.message}") if defined?(Rails)
      []
    end

    def fallback_note
      note(t("generic.fallback", expected: expected_answer), :fallback)
    end

    def note(text, source, error_pattern: nil, cause_de: nil, slot: nil, kind: nil, explanations: [])
      Note.new(text: text, source: source, error_pattern: error_pattern, cause_de: cause_de, slot: slot, kind: kind, card_refs: card_refs_safe, explanations: explanations)
    end

    def expected_answer
      @verdict.matched_variant.presence || Array(@exercise.answers).first.to_s
    end

    # --- patterns -----------------------------------------------------------------------------------------------
    def pattern_text(err)
      info = token_info(err[:slot])
      cards = rc_codes_for_slot(err[:slot]).filter_map { |code| @registry.rule_cards.card_for_rc(code) }
      # The government card (why this verb or preposition needs the case) is asked first: its notes name the cause; the rule-context card
      # follows for everything it knows better (gender, endings, noun phenomena).
      [ government_card, *cards ].compact.each do |card|
        card.error_patterns.each do |p|
          next unless matches?(p, err, info)

          return [ fill(p.note_de, placeholders(err, info)), p ]
        end
      end
      nil
    end

    def government_card
      return @government_card if defined?(@government_card)

      @government_card = Content::Exercises.government_card(@exercise, registry: @registry)
    rescue StandardError
      @government_card = nil
    end

    def matches?(pattern, err, info)
      side_matches?(pattern.expected, expected_candidates(info), err, info, :expected) &&
        side_matches?(pattern.given, given_candidates(err, info), err, info, :given)
    end

    def side_matches?(wanted, candidates, err, info, side)
      wanted = wanted.to_h.transform_keys(&:to_s)
      special = wanted.slice("ending", "typed")
      plain = wanted.except("ending", "typed")
      return false unless plain.empty? || candidates.any? { |f| plain.all? { |k, v| v_match?(f[k], v) } }
      return false if special["ending"] && !v_match?(ending_of(side == :expected ? expected_token(info) : err[:given], info), special["ending"])
      return false if special["typed"] && (side == :expected || typed_relation(err, info) != special["typed"])

      true
    end

    def v_match?(actual, wanted) = !actual.nil? && (wanted.is_a?(Array) ? wanted.map(&:to_s).include?(actual.to_s) : wanted.to_s == actual.to_s)

    def expected_candidates(info)
      (Array(info["facets"]) + [ { "word_class" => ROLE_WORD_CLASS[info["role"].to_s] } ]).map { |f| f.transform_keys(&:to_s) }
    end

    def given_candidates(err, info)
      facets = Array(err[:given_facets]).map { |f| f.transform_keys(&:to_s) }
      facets + [ { "word_class" => ROLE_WORD_CLASS[info["role"].to_s] } ]
    end

    def expected_token(info) = info["form"].to_s

    # ending of a token relative to the expected stem: "e", "en", ..., "zero".
    def ending_of(token, info)
      stem = info["stem_len_fold"].to_i
      folded = TextNormalizer.fold(token.to_s)
      return nil if folded.length < stem

      e = folded[stem..]
      e.empty? ? "zero" : e
    end

    def typed_relation(err, info)
      given = TextNormalizer.fold(err[:given])
      exp = TextNormalizer.fold(err[:expected])
      lemma = TextNormalizer.fold(info["lemma"].to_s)
      case info["role"].to_s
      when "adj"
        stem = info["stem_len_fold"].to_i
        "bare_adjective" if given.length <= stem && exp.length > stem
      when "noun"
        noun_relation(given, exp, lemma, info)
      end
    end

    def noun_relation(given, exp, lemma, info)
      noun = @registry.lexicon.noun(info["lemma"])
      return "plural_without_dat_n" if exp.end_with?("n") && given + "n" == exp
      return "plural_without_umlaut" if TextNormalizer.fold_marks(exp) != exp && TextNormalizer.fold_marks(given) == TextNormalizer.fold_marks(exp) && given != exp
      return "gen_without_s" if exp == given + "s" || exp == given + "es"
      return "ndecl_unchanged" if noun&.n_decl && given == lemma && exp != lemma
      return "singular" if noun && singular_forms(noun).include?(given) && exp != given

      nil
    end

    def singular_forms(noun)
      Grammar::Data::CASES.flat_map { |c| @registry.inflector.noun_forms(noun, c, "sg").first }.map { |f| TextNormalizer.fold(f) }.uniq
    rescue Grammar::InflectionError
      [ TextNormalizer.fold(noun.lemma) ]
    end

    # --- generic text ---------------------------------------------------------------------------------------------
    def generic_text(err)
      info = token_info(err[:slot])
      vals = placeholders(err, info)
      key = case err[:kind]
      when :case then "generic.case_differs"
      when :gn then "generic.gn_differs"
      when :case_and_gn then "generic.case_and_gn_differs"
      when :ending then "generic.ending_differs"
      when :wrong_word then "generic.wrong_word"
      when :unknown_form then "generic.unknown_form"
      when :plural_form then "generic.plural_form"
      when :same_form then "generic.same_form"
      else "generic.fallback"
      end
      text = t(key, **vals)
      trigger = @exercise.trigger_text_de.presence
      text = "#{text} #{trigger}" if trigger && %i[case case_and_gn].include?(err[:kind])
      text
    end

    # --- placeholders ----------------------------------------------------------------------------------------------
    def placeholders(err, info)
      ef = (info["facets"] || []).first.to_h.transform_keys(&:to_s)
      gf = best_given_facet(err, ef)
      {
        given: err[:given], expected: err[:expected], word: head_word, trigger_de: @exercise.trigger_text_de.to_s,
        case_expected_de: case_de(ef["case"]), case_given_de: case_de(gf["case"]), gn_expected_de: gn_de(ef["gn"]), gn_given_de: gn_de(gf["gn"]),
        form_expected_de: form_de(ef["verb_form"]), form_given_de: form_de(given_verb_form(err)),
        gn_de: gn_de(ef["gn"]), det_type_de: ef["det_type"] ? I18n.t("notes.det_type.#{ef['det_type']}", default: "") : "", lemma: info["lemma"].to_s
      }.transform_values(&:to_s)
    end

    def best_given_facet(err, ef)
      facets = Array(err[:given_facets]).map { |f| f.transform_keys(&:to_s) }.select { |f| f["case"] || f["gn"] }
      facets.min_by { |f| [ (f["case"] != ef["case"] ? 1 : 0) + (f["gn"] != ef["gn"] ? 1 : 0), f["gn"] == ef["gn"] ? 0 : 1 ] } || {}
    end

    def form_de(form) = form ? I18n.t("grammar_terms.verb_form.#{form}", default: "") : ""

    def given_verb_form(err) = Array(err[:given_facets]).map { |f| f.transform_keys(&:to_s) }.find { |f| f["verb_form"] }&.dig("verb_form")

    def case_de(c) = c ? I18n.t("grammar_terms.case.#{c}", default: "") : ""

    def gn_de(gn)
      return "" unless gn

      gn == "pl" ? I18n.t("grammar_terms.number.pl") : I18n.t("grammar_terms.gender.#{gn}", default: "")
    end

    def head_word
      @exercise.head_lemma.to_s
    end

    def fill(template, values)
      template.gsub(/\{(\w+)\}/) do
        key = Regexp.last_match(1).to_sym
        raise KeyError, "unknown placeholder #{key} in #{template.inspect}" unless values.key?(key)

        values[key]
      end
    end

    # --- exercise plumbing -------------------------------------------------------------------------------------------
    def token_info(slot)
      Array(@exercise.token_info)[slot].to_h.transform_keys(&:to_s)
    end

    def rc_codes_for_slot(slot)
      @slots_by_rc.select { |_code, slots| slots.include?(slot) }.keys
    end

    def derive_slots(exercise)
      return {} unless exercise.respond_to?(:exercise_rule_contexts)

      exercise.exercise_rule_contexts.includes(:rule_context).sort_by { |e| e.role == "primary" ? 0 : 1 }.to_h { |e| [ e.rule_context.code, Array(e.slots) ] }
    end

    # Card lookup must never break the note (mandatory fallback).
    def card_refs_safe
      @card_refs ||= @rc_cards || card_refs
    rescue StandardError
      @card_refs = []
    end

    def card_refs
      @slots_by_rc.keys.filter_map do |code|
        card = @registry.rule_cards.card_for_rc(code) or next
        { rc_code: code, card_id: card.id, title_de: card.title_de }
      end.uniq { |r| r[:card_id] }
    end
  end
end
