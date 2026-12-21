module Learning
  # Points (docs/02-architecture.md 6.6, AC-48/49/75). Strictly increasing with the rule's difficulty band, never negative.
  module Points
    BAND = { "A1" => 1, "A2" => 1, "B1" => 2, "B2" => 2, "C1" => 3, "C2" => 3 }.freeze
    DEFAULT_ESZETT_BONUS = 0 # no extra point for ß (owner, 2026-12-20)

    module_function

    def band(cefr) = BAND.fetch(cefr.to_s)

    # 0 for a wrong answer, otherwise the band, plus the eszett bonus when the learner typed a correct "ss".
    def for(correct:, band: nil, cefr_band: nil, eszett_typed: false, eszett_bonus: DEFAULT_ESZETT_BONUS)
      b = band || cefr_band or raise ArgumentError, "band required"
      return 0 unless correct

      b + (eszett_typed ? eszett_bonus : 0)
    end

    # Weight of one grammar decision by the level of its rule-context: one step per level, so a hard form counts for more than an easy one
    # ("deren", B2: 4; "die Fans", two A1 decisions: 2). Finer than BAND (which stays the band of a whole exercise).
    DECISION_WEIGHT = { "A1" => 1, "A2" => 2, "B1" => 3, "B2" => 4, "C1" => 5, "C2" => 6 }.freeze

    # Points of one gap, decision by decision (owner decisions 2026-11-29). Every rule-context the gap tests is one decision, worth
    # DECISION_WEIGHT of its level (`cefr_of`: rc_code -> "A1".."C1"; `band` when a level is unknown):
    #   agreement   the endings that carry case and gender (article, adjective, pronoun: every rule-context that is not NOUN.*). All or
    #               nothing: one wrong ending and all of them earn 0.
    #   noun forms  plural, n-Deklination, dative plural -n, genitive -s (NOUN.*): each right or wrong on its own, so "die Gäste" with a
    #               wrong article still earns the plural.
    # outcomes: [{rc_code:, correct:}] or Attribution::Outcome.
    def for_skills(outcomes:, band:, cefr_of: nil)
      outcomes = Array(outcomes).map { |o| o.respond_to?(:rc_code) ? [ o.rc_code.to_s, o.correct ] : [ o[:rc_code].to_s, o[:correct] ] }
      weight = ->(code) { DECISION_WEIGHT.fetch(cefr_of&.call(code).to_s, band) }
      agreement, noun = outcomes.partition { |code, _| !code.start_with?("NOUN.") }
      points = noun.sum { |code, ok| ok ? weight.call(code) : 0 }
      points += agreement.sum { |code, _| weight.call(code) } if agreement.all? { |_, ok| ok }
      points
    end

    # rc_code -> level, from a Learning::Catalog (nil for an unknown code).
    def cefr_lookup(catalog) = ->(code) { catalog.key?(code) ? catalog[code].cefr : nil }

    # The most a gap can give: every decision right.
    def max_for(rc_codes:, band:, cefr_of: nil) = for_skills(outcomes: Array(rc_codes).map { |c| { rc_code: c, correct: true } }, band: band, cefr_of: cefr_of)

    # {base:, bonus:, awarded:, reason:}, the shape of `points_breakdown` in the API.
    # With `outcomes` the base is counted skill by skill (for_skills); the ß bonus only comes with a fully right answer.
    def breakdown(correct:, band:, eszett_typed: false, eszett_bonus: DEFAULT_ESZETT_BONUS, outcomes: nil, cefr_of: nil)
      base = outcomes && !outcomes.empty? ? for_skills(outcomes: outcomes, band: band, cefr_of: cefr_of) : self.for(correct: correct, band: band)
      bonus = correct && eszett_typed ? eszett_bonus : 0
      { base: base, bonus: bonus, awarded: base + bonus, reason: bonus.positive? ? "eszett_typed" : nil }
    end

    # True when the matched answer contains an eszett and the learner typed that eszett (not "ss") in every such token.
    # A typed "ss" (verdict correct_transliterated) and ae/oe/ue transliterations earn no bonus.
    def eszett_typed?(typed:, expected:)
      expected = expected.to_s.unicode_normalize(:nfc)
      return false unless expected.include?("ß")

      typed = typed.to_s.unicode_normalize(:nfc)
      exp_tokens = expected.split
      typed_tokens = typed.split
      if exp_tokens.size == typed_tokens.size
        exp_tokens.zip(typed_tokens).all? { |e, t| !e.include?("ß") || t.include?("ß") }
      else
        typed.include?("ß")
      end
    end
  end
end
