module Learning
  # Picks the cards of one verb or preposition drill: "Welchen Fall verlangt helfen?" Mostly the words the learner keeps getting wrong
  # (the word memory), the rest never-seen words, easy ones first, never more than half of the cards with the same answer.
  module CaseDrillBuilder
    SIZE = 10
    MAX_MISSED = 6
    LEVEL_ORDER = GenderDrillBuilder::LEVEL_ORDER

    module_function

    def build(words:, stats:, at:, seed:, size: SIZE, pool: nil)
      rng = Random.new(seed)
      seen = ->(w) { WordMemory.seen?(stats[w.lemma]) }
      score = ->(w) { WordMemory.priority(stats[w.lemma], at) + rng.rand * 0.3 }
      cap = (size / 2.0).ceil
      used = []
      per_class = Hash.new(0)
      pick = lambda do |list, count|
        got = []
        list.each do |w|
          break if got.size >= count
          next if used.include?(w.lemma) || per_class[w.klass] >= cap

          used << w.lemma
          per_class[w.klass] += 1
          got << w
        end
        got
      end

      open_words = words.select { |w| seen.call(w) && !(WordMemory.learned?(stats[w.lemma]) && !WordMemory.due?(stats[w.lemma], at)) }
      missed = pick.call(open_words.sort_by { |w| -score.call(w) }, MAX_MISSED)

      rest_pool = words.reject { |w| seen.call(w) || used.include?(w.lemma) }
                       .sort_by { |w| [ LEVEL_ORDER.fetch(w.cefr, 2), rng.rand ] }.first(60).shuffle(random: rng)
      filler = pick.call(rest_pool, size - missed.size)
      # a short pool (all words learned): top up with anything left so a drill always has its size
      extra = pick.call(words.reject { |w| used.include?(w.lemma) }.shuffle(random: rng), size - missed.size - filler.size)

      # a verb the learner keeps getting wrong is drilled by producing the pronoun ("Ich helfe ___ (du)": dir), not by naming its case
      (missed + filler + extra).first(size).map do |w|
        card = (PronounCards.card_for(w.lemma, rng: rng) if missed.include?(w) && PronounCards.verb?(w.lemma)) ||
               CaseWords.card_for(w, rng: rng, pool: pool || words)
        card.merge("new" => !seen.call(w), "result" => nil, "answer" => nil)
      end.shuffle(random: rng)
    end
  end
end
