module Learning
  # Scrambled chip order for a served item. Delegates to Content::ChipScrambler when the content engine is loaded
  # (never equals the answer order for 2+ distinct chips, AC-1); the fallback gives the same guarantee.
  module ChipOrder
    module_function

    def call(chips, seed:)
      chips = Array(chips)
      if defined?(Content::ChipScrambler)
        Content::ChipScrambler.scramble(chips, seed: seed, answer_order: chips)
      else
        fallback(chips, seed)
      end
    end

    def fallback(chips, seed)
      return chips.dup if chips.uniq.size < 2

      rng = Random.new(seed)
      10.times do
        shuffled = chips.shuffle(random: rng)
        return shuffled if shuffled != chips
      end
      chips.rotate(1)
    end
  end
end
