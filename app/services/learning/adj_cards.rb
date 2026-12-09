module Learning
  # Adjective-ending cards built from the learner's own missed sentences: the sentence with only the adjective left open and four endings to
  # choose from ("Wegen ___ Wetters bleiben wir zu Hause. (schlecht)": schlechte / schlechten / schlechter / schlechtes). Owner, 2026-12-03:
  # "schlechtes Wetters" has to come back in the drill. The memory key of a card is the exercise and the adjective's slot ("ex:<id>:<slot>").
  module AdjCards
    ENDINGS = %w[em en er es e].freeze # longest first for the suffix match
    SHOWN = %w[e en er es].freeze

    module_function

    def key(exercise, slot) = "ex:#{exercise.public_id}:#{slot}"

    # The first adjective slot of an exercise, or nil.
    def adj_slot(exercise) = Array(exercise.token_info).index { |t| t["role"] == "adj" }

    # The same ending in ANOTHER sentence: same declension, case and gender of the adjective ("ein ehrlicher Lieferant" -> "mein neuer
    # Kollege"), so a retry tests the rule, not the memory of one sentence (owner, 2026-12-05). The card keeps the original key, so the
    # word memory stays on the learner's own missed sentence. nil when no other sentence has that ending.
    def sibling_for(key, rng: Random.new, exclude: [])
      _, pid, slot = key.to_s.split(":")
      ex = Exercise.find_by(public_id: pid) or return nil
      f = Array(Array(ex.token_info)[slot.to_i]&.dig("facets")).first or return nil
      pattern = %("decl":"#{f['decl']}","case":"#{f['case']}","gn":"#{f['gn']}")
      # hand-written sentences of the seed bank first, generated ones only where the seed bank has none; never corpus sentences, which can
      # read oddly out of context ("Zu ___ Fieber führt oft falsche Planung")
      scope = Exercise.servable.where.not(id: ex.id).where("CAST(token_info AS TEXT) LIKE ?", "%#{pattern}%")
      seeds = scope.where(source: "seed").limit(400).pluck(:id).shuffle(random: rng)
      mocks = scope.where(source: "mock").limit(400).pluck(:id).shuffle(random: rng)
      # seeds and generated sentences together: the seed bank alone has 2–19 per ending, which loops (owner, 2026-12-07: "the same 5 in a
      # loop"); hand-written ones still come first in each shuffle half
      (seeds.first(20) + mocks.first(20)).shuffle(random: rng).each do |id|
        other = Exercise.find(id)
        s = adj_slot(other) or next
        next unless Array(other.token_info)[s].dig("facets", 0)&.slice("decl", "case", "gn") == f.slice("decl", "case", "gn")
        next if other.head_lemma.present? && other.head_lemma == ex.head_lemma

        card = card_for(key(other, s)) or next
        next if exclude.include?(card["sentence"])

        return card.merge("lemma" => key)
      end
      nil
    end

    # Why that case: the reason of the sentence when a preposition or verb asks for it ("„nach“ verlangt immer den Dativ."), so the ending
    # comes with its cause (owner, 2026-12-06: "this doesn't say that nach requires dative"). nil for a case nothing in the sentence asks for.
    def why(ex, kase)
      kind, lemma = ex.trigger_key.to_s.split(":", 2)
      return nil if ex.trigger_text_de.blank? || %w[nom].include?(kase.to_s)

      word = %w[verb prep].include?(kind) && CaseWords.find(kind, lemma) or return nil
      fits = word.klass == kase.to_s || (word.klass == "wechsel" && %w[akk dat].include?(kase.to_s)) || (word.klass == "datakk" && %w[akk dat].include?(kase.to_s))
      fits ? ex.trigger_text_de : nil
    end

    def card_for(key, rng: nil)
      _, pid, slot = key.to_s.split(":")
      ex = Exercise.find_by(public_id: pid) or return nil
      tokens = Array(ex.token_info)
      slot = slot.to_i
      t = tokens[slot] or return nil
      return nil unless t["role"] == "adj"

      return nil unless ex.status == "active" # a retired sentence (odd, or "ein Glas kalten Wassers") is not practised again
      f0 = Array(t["facets"]).first || {}
      # the Genitiv after a measure word ("ein Glas kalten Wassers") is old-fashioned; today one says "ein Glas kaltes Wasser" (owner, 2026-12-06)
      return nil if f0["case"] == "gen" && Content::GenitiveReason.measure?(Content::GenitiveReason.head_before(ex.sentence_before))

      words = Array(ex.answers).first.to_s.split
      return nil unless words.size == tokens.size

      form = (t["form"].presence || words[slot]).to_s
      ending = ENDINGS.find { |e| form.end_with?(e) } or return nil
      stem = form.delete_suffix(ending)

      shown = words.each_with_index.map { |w, i| i == slot ? "___" : w }.join(" ")
      sentence = [ ex.sentence_before, shown, ex.sentence_after ].join(" ").gsub(/\s+([.,!?;:])/, '\1').squeeze(" ").strip
      endings = SHOWN.dup
      endings[2] = "em" if ending == "em" # -em (mit kaltem Wasser) takes the place of -er
      f = Array(t["facets"]).first || {}
      { "why" => why(ex, f["case"]), "format" => "adj", "lemma" => key, "word" => t["lemma"], "sentence" => sentence, "form" => form, "ending" => ending,
        "options" => endings.map { |e| stem + e }, "full" => sentence.sub("___", form),
        "case" => f["case"], "gn" => f["gn"], "decl" => f["decl"], "noun" => ex.head_lemma, "trigger" => (ex.trigger_key if why(ex, f["case"])),
        "result" => nil, "answer" => nil }
    end

    # The noun whose GENDER the learner got wrong, when the picked ending is right for the case and declension but another gender
    # ("gutes Musik": -es is neuter Akkusativ, Musik is feminine; owner, 2026-12-07); nil when the ending is wrong for another reason.
    # [kind, lemma] of the verb / preposition whose CASE the learner missed, when the picked ending is right for the gender and declension
    # but another case ("starker Kaffee" after „trinken“: -er is the Nominativ; owner, 2026-12-07); nil otherwise or without a trigger.
    def case_slip(card, answer)
      kind, lemma = card["trigger"].to_s.split(":", 2)
      return nil unless %w[verb prep].include?(kind) && answer != card["form"]

      stem = card["form"].to_s.delete_suffix(card["ending"].to_s)
      ending = answer.to_s.delete_prefix(stem)
      paradigms = Grammar::Registry.current.paradigms
      other = %w[nom akk dat gen].reject { |k| k == card["case"] }
      other.any? { |k| paradigms.adj_ending(card["decl"], k, card["gn"]) == ending } ? [ kind, lemma ] : nil
    end

    def gender_slip(card, answer)
      return nil if card["noun"].blank? || answer == card["form"]
      # a plural noun has no gender in the phrase: "zwei neuen Mitarbeiter" is a case or declension slip, never a gender one (owner, 2026-12-09)
      return nil if card["gn"] == "pl"

      stem = card["form"].to_s.delete_suffix(card["ending"].to_s)
      ending = answer.to_s.delete_prefix(stem)
      paradigms = Grammar::Registry.current.paradigms
      others = %w[m f n].reject { |gn| gn == card["gn"] }
      others.any? { |gn| paradigms.adj_ending(card["decl"], card["case"], gn) == ending } ? card["noun"] : nil
    end
  end
end
