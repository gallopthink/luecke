module Learning
  # Picks the 10 cards of one n-Deklination word drill from the word bank and what the learner's word memory says.
  #   "yn"     one word, "n-Deklination: Ja oder Nein?"
  #   "pick4"  four words, "Welches hat n-Deklination?" (one right, three look-alikes). Guessing is 25 % instead of 50 %, so the further
  #            the learner has come the more of these there are: none in the first drill, then one, plus one per two drills done and one
  #            per three words learned, up to MAX_PICK4.
  # Words are ranked by WordMemory.priority (trip-ups and due words first, never-seen words after). At most MAX_NEW never-seen words per
  # drill as long as there are seen words to fill it with (the very first drills are all new by necessity). Half of the yes/no cards are
  # n-Deklination words and half look-alikes, so "Ja" is never the safe answer.
  module WordDrillBuilder
    SIZE = 10
    MAX_NEW = 4
    MAX_PICK4 = 6

    module_function

    def pick4_count(learned:, drills_done:, seen_n_decl:)
      return 0 if drills_done < 1

      [ 1 + (drills_done - 1) / 2 + learned / 3, MAX_PICK4, seen_n_decl ].min
    end

    # words: [NDeclWords::Word]; stats: { lemma => stat }; returns an Array of card Hashes (string keys, JSON-safe).
    def build(words:, stats:, at:, seed:, drills_done:, size: SIZE)
      rng = Random.new(seed)
      seen = ->(w) { WordMemory.seen?(stats[w.lemma]) }
      ranked = ->(list) { list.sort_by { |w| -(WordMemory.priority(stats[w.lemma], at) + rng.rand * 0.3) } }
      n_pool = ranked.call(words.select(&:n_decl))
      c_pool = ranked.call(words.reject(&:n_decl))
      used = []

      # `count` words from `pool`, never-seen ones only up to `new_cap` (relaxed when the seen words run out)
      take = lambda do |pool, count, new_cap: MAX_NEW, seen_only: false|
        picked = []
        [ new_cap, Float::INFINITY ].each do |cap|
          pool.each do |w|
            break if picked.size >= count
            next if used.include?(w.lemma)
            next if seen_only && !seen.call(w)
            next if !seen.call(w) && picked.count { |p| !seen.call(p) } >= cap

            used << w.lemma
            picked << w
          end
          break if picked.size >= count || seen_only
        end
        picked
      end

      learned = words.count { |w| WordMemory.learned?(stats[w.lemma]) }
      seen_n = words.count { |w| w.n_decl && seen.call(w) }
      pick4 = [ pick4_count(learned: learned, drills_done: drills_done, seen_n_decl: seen_n), c_pool.size / 3 ].min
      cards = []
      pick4.times do
        target = take.call(n_pool, 1, seen_only: true).first or break
        distractors = take.call(c_pool, 3, new_cap: Float::INFINITY)
        break unless distractors.size == 3

        options = ([ target ] + distractors).shuffle(random: rng)
        cards << { "format" => "pick4", "target" => target.lemma, "options" => options.map(&:to_card), "result" => nil, "answer" => nil }
      end

      remaining = size - cards.size
      yes = (remaining / 2.0).round
      yes_words = take.call(n_pool, yes, new_cap: MAX_NEW / 2)
      no_words = take.call(c_pool, remaining - yes_words.size, new_cap: MAX_NEW - MAX_NEW / 2)
      # a pool that ran short is topped up from the other one, keeping the balance as well as it can
      short = remaining - yes_words.size - no_words.size
      extra = short.positive? ? take.call(yes_words.size <= no_words.size ? n_pool : c_pool, short) : []
      (yes_words + no_words + extra).each { |w| cards << yn_card(w, stats) }

      cards = cards.shuffle(random: rng)
      first_yn = cards.index { |c| c["format"] == "yn" }
      cards[0], cards[first_yn] = cards[first_yn], cards[0] if first_yn && cards.first["format"] != "yn"
      cards
    end

    def yn_card(word, stats)
      word.to_card.merge("format" => "yn", "new" => !WordMemory.seen?(stats[word.lemma]), "result" => nil, "answer" => nil)
    end
  end
end
