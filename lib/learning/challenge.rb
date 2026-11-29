module Learning
  # Keeps a round in the sweet spot of difficulty: hard enough to learn from, easy enough never to frustrate. Pure.
  #
  # The research (docs/07-adaptive-engine.md "Challenge"): learning is fastest at about 85 % right answers (Wilson et al. 2019, "The Eighty Five
  # Percent Rule"); spaced-repetition schedulers review at about 85-90 % predicted recall (FSRS default 0.9); Memrise's reviews landed just before
  # an item would be forgotten. Lücke used to fill 6-8 of 10 slots with the rules and words the learner was weakest at, so rounds ran at 50-60 %.
  #
  # A round now has a budget of HARD slots (new rule-contexts, weak ones, verbs / prepositions being learned); every other slot CONSOLIDATES
  # something the learner already half knows, due first (spaced review at the edge of forgetting). The budget follows the learner's own
  # recent accuracy, a closed loop: under the target the next round gets fewer hard slots, above it more.
  module Challenge
    module_function

    # Share right among the last `window` answers, or nil with too little history.
    def accuracy(results, params)
      c = params.challenge
      recent = Array(results).last(c.window)
      return nil if recent.size < c.min_history

      recent.count { |r| r }.fdiv(recent.size)
    end

    # Number of hard slots in the next round: `base` at the target accuracy, one more / one fewer per `step` above / below it.
    def hard_budget(results, params)
      c = params.challenge
      acc = accuracy(results, params)
      return c.hard_base if acc.nil?

      (c.hard_base + ((acc - c.target) / c.step).round).clamp(c.hard_min, c.hard_max)
    end

    # How the hard slots are shared: in turn a weak rule-context, a new one, a focus verb / preposition (round robin, in that order, so a
    # budget of 1 drills the weakest thing and a struggling learner gets nothing new). A kind without supply hands its turn to the next one;
    # a strong learner with nothing weak therefore moves on to new material quickly.
    TURNS = %i[drill frontier trigger].freeze

    def allocation(hard, avail:, triggers:, params:)
      supply = { drill: avail[:drill].to_i, frontier: avail[:frontier].to_i.positive? ? hard : 0, trigger: triggers.to_i }
      share = { drill: 0, frontier: 0, trigger: 0 }
      turn = 0
      hard.times do
        kind = TURNS.size.times.map { |k| TURNS[(turn + k) % TURNS.size] }.find { |k| share[k] < supply[k] }
        break unless kind

        share[kind] += 1
        turn = TURNS.index(kind) + 1
      end
      share[:drill] += hard - share.values.sum # nothing at all available: the selector falls back from drill
      share[:frontier] = 1 if share[:frontier].zero? && avail[:frontier].to_i.positive? # always one new thing per round: progress never stops
      share
    end

    # Predicted success above which a rule-context counts as "half known" and is consolidated rather than drilled.
    def consolidating?(effective, params) = effective >= params.challenge.hard_below
  end
end
