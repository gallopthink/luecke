require "zlib"

module Content
  # Deterministic chip order for a served item (AC-1): never equals the answer order when there are 2+ distinct chips.
  module ChipScrambler
    module_function

    # chips: base-form chips (any order). answer_order: the order of the correct answer (default: chips as given).
    # seed: Integer or String (e.g. the session item id).
    def scramble(chips, seed:, answer_order: nil)
      chips = chips.to_a
      answer = (answer_order || chips).to_a
      return chips.dup if chips.uniq.size < 2

      rng = Random.new(seed.is_a?(Integer) ? seed : Zlib.crc32(seed.to_s))
      20.times do
        shuffled = chips.shuffle(random: rng)
        return shuffled unless shuffled == answer
      end
      chips.permutation.find { |perm| perm != answer } || chips.dup
    end
  end
end
