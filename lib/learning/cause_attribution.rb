module Learning
  # Which rule a wrong word really hurts, from its cause (Learning::ErrorCause), so the per-rule mastery and the weak list show the
  # learner's real gaps (owner, 2026-12-07: "feed the matrix into the rule scores"). Pure.
  #
  #   plural rules (NOUN.PL.*)   the plural was formed right and only an ending is off (mit den Tage: Dativ -n; einer Minuten: an ending
  #                              added; des Kunde: n-Deklination)                                     -> counted as RIGHT
  #                              the noun just follows a phrase the learner built in another case / number (dem Kind for den Kindern:
  #                              the plural was never attempted, the article shows the slip)          -> NOT counted (weight 0)
  #   adjective rules (ADJ.*)    the adjective agrees with the learner's own wrong article (einem frischen Brötchen)
  #                                                                                                   -> NOT counted: the article's rule is
  #   everything else            as before: a wrong word is a miss of every rule on its slot
  module CauseAttribution
    PLURAL_FORM_RIGHT = %i[dat_pl_n gen_s ending_added n_decl].freeze
    PHRASE = %i[number case case_and_gender ambiguous].freeze

    module_function

    # outcomes: [Attribution::Outcome]; rc_slots: {code => [slots]}; causes: ErrorCause.call(...)[:causes].
    def adjust(outcomes, rc_slots, causes)
      by_slot = causes.select { |c| c[:slot] }.to_h { |c| [ c[:slot], c ] }
      phrase_slip = causes.any? { |c| %w[det pron].include?(c[:role].to_s) && PHRASE.include?(c[:cause]) }
      outcomes.map do |o|
        next o if o.correct

        wrong = Array(rc_slots[o.rc_code]).filter_map { |s| by_slot[s] }
        next o if wrong.empty?

        verdicts = wrong.map { |c| verdict(o.rc_code, c, phrase_slip) }
        if verdicts.all?(:right) then Attribution::Outcome.new(o.rc_code, true, o.weight)
        elsif verdicts.all? { |v| %i[right skip].include?(v) } then Attribution::Outcome.new(o.rc_code, false, 0.0)
        else o
        end
      end
    end

    def verdict(code, cause, phrase_slip)
      kind = cause[:cause]
      if code.start_with?("NOUN.PL.") && cause[:role].to_s == "noun"
        return :right if PLURAL_FORM_RIGHT.include?(kind)
        return :skip if phrase_slip && PHRASE.include?(kind)
      end
      return :skip if code.start_with?("ADJ.") && kind == :follows_article

      :miss
    end
  end
end
