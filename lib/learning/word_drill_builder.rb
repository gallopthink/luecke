module Learning
  # Picks the cards of one n-Deklination word drill. Every card is "pick4": four nouns, "Welches Wort hat die n-Deklination?", one
  # n-Deklination word and three look-alikes. (The old yes/no card is gone: once the drill holds only words that need practice, every one of
  # them was an n-Deklination word and "Ja" was always right — owner, 2026-12-02.)
  # Targets are ranked by WordMemory.priority (trip-ups and due words first); look-alikes the learner wrongly took for n-Deklination
  # before come first among the distractors, the rest are drawn at random.
  module WordDrillBuilder
    SIZE = 10

    module_function

    # words: [NDeclWords::Word]; stats: { lemma => stat }; returns an Array of card Hashes (string keys, JSON-safe).
    # drills_done is accepted for the callers and no longer used.
    def build(words:, stats:, at:, seed:, drills_done: 0, size: SIZE)
      rng = Random.new(seed)
      ranked = ->(list) { list.sort_by { |w| -(WordMemory.priority(stats[w.lemma], at) + rng.rand * 0.3) } }
      targets = ranked.call(words.select(&:n_decl))
      lookalikes = words.reject(&:n_decl)
      missed_alike = lookalikes.select { |w| (s = stats[w.lemma]) && s.last_result == false }
      pool = ranked.call(missed_alike) + (lookalikes - missed_alike).shuffle(random: rng)
      count = [ size, targets.size, pool.size / 3 ].min
      targets.first(count).map { |t| pick4_card(t, pool.shift(3), rng) }
    end

    def pick4_card(target, distractors, rng)
      options = ([ target ] + distractors).shuffle(random: rng)
      { "format" => "pick4", "target" => target.lemma, "options" => options.map(&:to_card), "result" => nil, "answer" => nil }
    end

    # A new pick4 card for `lemma` with three fresh random look-alikes (the retry of a missed card), or nil.
    def card_for(lemma, words: NDeclWords.all, rng: Random.new)
      target = words.find { |w| w.lemma == lemma && w.n_decl } or return nil
      pick4_card(target, words.reject(&:n_decl).sample(3, random: rng), rng)
    end
  end
end
