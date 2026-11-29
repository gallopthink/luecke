module Learning
  # Slot composition of one session (docs/02-architecture.md 6.3): drill x6, frontier x3, review x1 by default.
  # Pure; the only randomness is the injected rng (order of the slots).
  module Plan
    KINDS = %w[placement drill frontier review].freeze

    module_function

    # counts_available: how many RCs could serve each kind, e.g. {drill: 4, frontier: 12, review: 0}.
    # Returns the slot kinds in play order, e.g. ["drill", "frontier", "drill", ...].
    # `hard` (Learning::Challenge): the number of hard slots of the round. With it the round is built around the sweet spot (challenge_slots);
    # without it the fixed 6/3/1 composition below applies.
    def build(counts_available:, placement: false, size: nil, params: Params.default, rng: Random.new(0), triggers: 0, hard: nil)
      size ||= params.session.size
      return Array.new(size, "placement") if placement

      avail = { drill: 0, frontier: 0, review: 0 }.merge(counts_available.to_h.transform_keys(&:to_sym))
      return challenge_slots(avail, size, hard, triggers, params, rng) if hard
      counts = distribute(avail, size, params)
      slots = order(counts, rng)
      triggers.positive? ? with_trigger_slots(slots, triggers, rng) : slots
    end

    # A round in the sweet spot: `hard` slots (one new rule-context, then focus verbs / prepositions and weak rule-contexts in turn), one review
    # slot when something is secure, every other slot "consolidate" (a half-known rule-context, due first). The round opens and closes with an
    # easy slot and the hard ones are spread out between them, so two hard items never follow each other while there is room.
    def challenge_slots(avail, size, hard, triggers, params, rng)
      hard = hard.clamp(0, [ size - 3, 0 ].max)
      share = Challenge.allocation(hard, avail: avail, triggers: triggers, params: params)
      review = avail[:review].to_i.positive? && size - hard > 2 ? 1 : 0
      hard_kinds = (Array.new(share[:frontier], "frontier") + Array.new(share[:trigger], "trigger") + Array.new(share[:drill], "drill")).shuffle(random: rng)
      easy_kinds = Array.new(size - hard_kinds.size - review, "consolidate") + Array.new(review, "review")
      if (i = easy_kinds.index("consolidate"))
        rest = easy_kinds.dup.tap { |a| a.delete_at(i) }
        easy_kinds = [ "consolidate" ] + rest.shuffle(random: rng) # the round opens with something the learner half knows
      end
      spread(hard_kinds, easy_kinds, size)
    end

    # Hard kinds at evenly spaced positions strictly inside the round, easy kinds (in their order) everywhere else.
    def spread(hard_kinds, easy_kinds, size)
      slots = Array.new(size)
      inner = (1..size - 2).to_a
      hard_kinds.each_with_index do |kind, i|
        want = ((i + 1) * size.fdiv(hard_kinds.size + 1)).round
        pos = inner.min_by { |p| [ (p - want).abs, p ] }
        break unless pos

        slots[pos] = kind
        inner.delete(pos)
      end
      easy = easy_kinds.dup
      slots.map { |s| s || easy.shift || "drill" }
    end

    # Some drill slots become "trigger" slots (the learner's focus verbs and prepositions, Learning::TriggerPicker). Never slot 1, and
    # at least one drill slot stays.
    def with_trigger_slots(slots, wanted, rng)
      candidates = slots.each_index.select { |i| i.positive? && slots[i] == "drill" }
      n = [ wanted, candidates.size - 1 ].min
      return slots unless n.positive?

      slots = slots.dup
      candidates.shuffle(random: rng).first(n).each { |i| slots[i] = "trigger" }
      slots
    end

    # Slot counts per kind after the scarcity rules: no frontier RC -> frontier slots become drill; no mastered RC ->
    # the review slot becomes drill; no drill RC -> drill slots become frontier, then review (at most max_review);
    # at least one frontier slot whenever a frontier RC exists (AC-16).
    def distribute(avail, size, params)
      base = scaled(params.plan, size)
      drill = base[:drill]
      frontier = base[:frontier]
      review = [ base[:review], params.session.max_review ].min
      review = 0 if avail[:review].zero?
      frontier = 0 if avail[:frontier].zero?
      frontier = 1 if avail[:frontier].positive? && frontier.zero? && size > 1
      drill = size - frontier - review

      if avail[:drill].zero?
        moved_f = avail[:frontier].positive? ? drill : 0
        frontier += moved_f
        drill -= moved_f
        extra_r = avail[:review].positive? ? [ drill, params.session.max_review - review ].min : 0
        review += extra_r
        drill -= extra_r
      end
      { drill: drill, frontier: frontier, review: review }
    end

    def scaled(plan, size)
      total = plan.drill + plan.frontier + plan.review
      return { drill: plan.drill, frontier: plan.frontier, review: plan.review } if total == size

      raw = { drill: plan.drill, frontier: plan.frontier, review: plan.review }.transform_values { |v| v * size / total.to_f }
      floors = raw.transform_values(&:floor)
      leftover = size - floors.values.sum
      raw.keys.sort_by { |k| -(raw[k] - floors[k]) }.first(leftover).each { |k| floors[k] += 1 }
      floors
    end

    # Shuffle, then repair: slot 1 is a drill (a returning learner starts with what they know is weak), and no two
    # non-drill slots stand next to each other in the first three positions.
    def order(counts, rng)
      slots = counts.flat_map { |kind, n| Array.new(n, kind.to_s) }.shuffle(random: rng)
      move_first_drill_to_front(slots)
      (1..2).each do |i|
        next unless i < slots.size && slots[i] != "drill" && slots[i - 1] != "drill"

        j = (i + 1...slots.size).find { |k| slots[k] == "drill" }
        slots[i], slots[j] = slots[j], slots[i] if j
      end
      slots
    end

    def move_first_drill_to_front(slots)
      i = slots.index("drill")
      slots[0], slots[i] = slots[i], slots[0] if i && i != 0
    end
  end
end
