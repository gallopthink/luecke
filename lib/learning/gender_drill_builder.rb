module Learning
  # Picks the cards of one gender drill: single nouns, "Welcher Artikel passt: der, die oder das?". Mostly the words the learner keeps
  # getting wrong (the word memory, kind "gender"), the rest words with the same ending as those, then plain A1/A2 nouns, so the drill is
  # never only one gender and a miss like "das Auto" is met again together with its look-alikes.
  module GenderDrillBuilder
    SIZE = 10
    MAX_MISSED = 6
    MAX_NEW = 4
    MAX_PER_GENDER = 6
    RELATED = 2
    LEVEL_ORDER = { "A1" => 0, "A2" => 1, "B1" => 2, "B2" => 3, "C1" => 4, "C2" => 5 }.freeze

    module_function

    def build(words:, stats:, at:, seed:, size: SIZE)
      rng = Random.new(seed)
      seen = ->(w) { WordMemory.seen?(stats[w.lemma]) }
      score = ->(w) { WordMemory.priority(stats[w.lemma], at) + rng.rand * 0.3 }
      used = []
      per_gender = Hash.new(0)
      pick = lambda do |list, count|
        got = []
        list.each do |w|
          break if got.size >= count
          next if used.include?(w.lemma) || per_gender[w.gender] >= MAX_PER_GENDER

          used << w.lemma
          per_gender[w.gender] += 1
          got << w
        end
        got
      end

      # 1. the words the learner has been shown and not secured, worst first
      open_words = words.select { |w| seen.call(w) && !(WordMemory.learned?(stats[w.lemma]) && !WordMemory.due?(stats[w.lemma], at)) }
      missed = pick.call(open_words.sort_by { |w| -score.call(w) }, MAX_MISSED)

      # 2. words that end like the missed ones (never seen yet): the pattern is what is learned
      ending = ->(w) { w.lemma.downcase[-3..] || w.lemma.downcase }
      endings = missed.map { |w| ending.call(w) }.uniq
      related_pool = words.reject { |w| seen.call(w) || used.include?(w.lemma) }.select { |w| endings.include?(ending.call(w)) }
      related = pick.call(related_pool.shuffle(random: rng), RELATED)

      # 3. everything else: easy never-seen nouns, spread over the three genders
      rest_pool = words.reject { |w| seen.call(w) || used.include?(w.lemma) }.sort_by { |w| [ LEVEL_ORDER.fetch(w.cefr, 2), rng.rand ] }.first(300).shuffle(random: rng)
      filler = pick.call(rest_pool, size - missed.size - related.size)

      cards = (missed + related + filler).first(size).map { |w| w.to_card.merge("new" => !seen.call(w), "result" => nil, "answer" => nil) }
      cards.shuffle(random: rng)
    end
  end
end
