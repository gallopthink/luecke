module Learning
  # Picks the plural cards of a drill: "Wie lautet der Plural? der Gast" with four plurals to choose from. The words the learner missed
  # (word memory, kind "plural") first, worst first; then the other seen words that are due. Never-seen words only to fill up.
  module PluralDrillBuilder
    SIZE = 10

    module_function

    def build(words:, stats:, at:, seed:, size: SIZE)
      rng = Random.new(seed)
      seen, fresh = words.partition { |w| WordMemory.seen?(stats[w.lemma]) }
      ranked = seen.sort_by { |w| [ -WordMemory.priority(stats[w.lemma], at), w.lemma ] }
      picked = ranked.first(size)
      picked += fresh.shuffle(random: rng).first(size - picked.size) if picked.size < size
      picked.map { |w| w.to_card(seed: seed).merge("new" => !WordMemory.seen?(stats[w.lemma]), "result" => nil, "answer" => nil) }
    end
  end
end
