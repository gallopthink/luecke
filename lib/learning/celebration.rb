module Learning
  # The big "everything right" celebration (grand headline, most confetti) needs at least PERFECT_MIN answers: 3 out of 3 is not an
  # achievement worth it (owner, 2026-12-03). A shorter flawless set gets the "very good" level instead.
  module Celebration
    PERFECT_MIN = 10

    module_function

    def perfect?(correct, of) = of.to_i >= PERFECT_MIN && correct.to_i == of.to_i
  end
end
