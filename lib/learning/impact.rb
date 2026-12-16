module Learning
  # How much a mistake in a topic hurts how the learner sounds (owner, 2026-12-16: "messing up sentence structure and prepositions makes me
  # sound a lot worse than en vs em"). A wrong word order or preposition is heard in every sentence and reads as a translation; a wrong ending
  # is heard as a slip. The weight multiplies the drill priority and the pace at which new rule-contexts of a topic are introduced; the learner's
  # own mistakes still decide WHICH rule-contexts are drilled (a weak ending is drilled, just less often than an equally weak word order).
  module Impact
    WEIGHTS = {
      "satzbau" => 2.0, "praepositionen" => 2.0,
      "verben" => 1.2,
      "nominativ" => 1.0, "akkusativ" => 1.0, "dativ" => 1.0, "genitiv" => 0.9, "pronomen" => 1.0,
      "nomen" => 0.8, "adjektivendungen" => 0.75
    }.freeze

    module_function

    def of(topic) = WEIGHTS.fetch(topic.to_s, 1.0)

    def for_code(catalog, code) = of(catalog[code]&.topic)

    # A high-impact topic must be more solid before it stops being drilled: its "still weak" bar (thresholds.mid) and its "secure" bar
    # (thresholds.mastered) rise with the weight (word order at 2.0: weak below 0.65 instead of 0.55, secure from 0.80 instead of 0.75).
    def mid_for(th, catalog, code) = [ th.mid + 0.1 * (for_code(catalog, code) - 1.0), th.mastered - 0.05 ].min

    def mastered_for(th, catalog, code) = [ th.mastered + 0.05 * [ for_code(catalog, code) - 1.0, 0 ].max, 0.9 ].min

    # Topics with many rule-contexts (35 adjective endings against 11 word-order rule-contexts) would otherwise win the drill slots by their
    # number alone: each rule-context's share is divided by the square root of how many of its topic's rule-contexts compete in the same list.
    def topic_damping(codes, catalog)
      counts = codes.each_with_object(Hash.new(0)) { |c, h| h[catalog[c]&.topic] += 1 }
      codes.to_h { |c| [ c, 1.0 / Math.sqrt([ counts[catalog[c]&.topic], 1 ].max) ] }
    end
  end
end
