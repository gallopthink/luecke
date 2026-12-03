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

    def card_for(key, rng: nil)
      _, pid, slot = key.to_s.split(":")
      ex = Exercise.find_by(public_id: pid) or return nil
      tokens = Array(ex.token_info)
      slot = slot.to_i
      t = tokens[slot] or return nil
      return nil unless t["role"] == "adj"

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
      { "format" => "adj", "lemma" => key, "word" => t["lemma"], "sentence" => sentence, "form" => form, "ending" => ending,
        "options" => endings.map { |e| stem + e }, "full" => sentence.sub("___", form),
        "case" => f["case"], "gn" => f["gn"], "decl" => f["decl"], "result" => nil, "answer" => nil }
    end
  end
end
