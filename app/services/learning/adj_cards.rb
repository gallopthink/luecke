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
    # a corpus sentence that reads well alone: does not open with a pronoun or adverb that refers back ("Er …", "Das …", "Dort …", "Dann …")
    BACK_REFERENCES = %w[Er Sie Es Das Dies Diese Dieser Dort Dann Da Damit Deshalb Darum Trotzdem Ihm Ihn Ihr Ihnen Sein Seine].freeze
    STANDALONE_SQL = "NOT (#{BACK_REFERENCES.map { |w| "exercises.sentence_before LIKE '#{w} %'" }.join(" OR ")})".freeze

    def sibling_for(key, rng: Random.new, exclude: [])
      _, pid, slot = key.to_s.split(":")
      ex = Exercise.find_by(public_id: pid) or return nil
      f = Array(Array(ex.token_info)[slot.to_i]&.dig("facets")).first or return nil
      pattern = %("decl":"#{f['decl']}","case":"#{f['case']}","gn":"#{f['gn']}")
      # hand-written sentences of the seed bank first, generated ones only where the seed bank has none; never corpus sentences, which can
      # read oddly out of context ("Zu ___ Fieber führt oft falsche Planung")
      all = DeclIndex.ids(f["decl"], f["case"], f["gn"]).reject { |id, _| id == ex.id }
      seeds = all.select { |_, src| src == "seed" }.map(&:first).shuffle(random: rng).first(400)
      mocks = all.select { |_, src| src == "mock" }.map(&:first).shuffle(random: rng).first(400)
      # real corpus sentences too, the ones that stand on their own (short, not opening with a word that points back to a sentence
      # before): far more nouns and adjectives than the frames have (owner, 2026-12-13: "komplettes Chaos too often, vocabulary too limited")
      corpus_ids = all.select { |_, src| src == "corpus" }.map(&:first).shuffle(random: rng).first(2000)
      corpus = Exercise.where(id: corpus_ids).where(STANDALONE_SQL).limit(400).pluck(:id).shuffle(random: rng)
      # seeds and generated sentences together: the seed bank alone has 2–19 per ending, which loops (owner, 2026-12-07: "the same 5 in a
      # loop"); hand-written ones still come first in each shuffle half
      (seeds.first(15) + mocks.first(15) + corpus.first(15)).shuffle(random: rng).each do |id|
        other = Exercise.servable.find_by(id: id) or next
        s = adj_slot(other) or next
        next unless Array(other.token_info)[s].dig("facets", 0)&.slice("decl", "case", "gn") == f.slice("decl", "case", "gn")
        next if other.head_lemma.present? && other.head_lemma == ex.head_lemma

        card = card_for(key(other, s)) or next
        next if exclude.include?(card["sentence"]) || exclude.include?(card["form"])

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

    # A phrase card with this noun after an article in the singular ("neben ___" -> "der kaputten Steckdose"): the noun's gender asked
    # inside a sentence, not as der/die/das alone. nil when the bank has no such sentence.
    def noun_card(noun, rng: Random.new, exclude: [])
      ids = Exercise.servable.where(head_lemma: noun.to_s).limit(80).pluck(:id).shuffle(random: rng)
      ids.first(25).each do |id|
        ex = Exercise.find(id)
        slot = adj_slot(ex) or next
        card = card_for(key(ex, slot)) or next
        next unless card["det"].present? && card["gn"] != "pl" && card["noun"] == noun && card["phrase_cases"].present?
        next if exclude.include?(card["sentence"])

        return card
      end
      nil
    end

    # The noun with its article in a sentence ("Wir haben ___ erreicht." -> das Limit / den Limit / der Limit / dem Limit): for nouns the
    # bank has no adjective sentence for. Choices: the right article, the same article in another case, and the articles of the other
    # genders in this case, so neither the gender nor the case can be read off them. A "pron"-format card (the choice view of the case
    # cards) carrying phrase_cases / phrase_genders for the gender reading.
    def noun_det_card(noun, rng: Random.new, exclude: [])
      paradigms = Grammar::Registry.current.paradigms
      inflector = Grammar::Registry.current.inflector
      ids = Exercise.servable.where(head_lemma: noun.to_s).limit(80).pluck(:id).shuffle(random: rng)
      ids.first(25).each do |id|
        ex = Exercise.find(id)
        tokens = Array(ex.token_info)
        i = tokens.index { |t| t["role"] == "noun" && t["lemma"] == noun } or next
        next unless i.positive? && tokens[i - 1]["role"] == "det"

        det = tokens[i - 1]
        f = Array(det["facets"]).first || {}
        kase, gn, dtype = f["case"], f["gn"], f["det_type"]
        next if gn.blank? || gn == "pl" || kase.blank?

        words = Array(ex.answers).first.to_s.split
        next unless words.size == tokens.size

        lexeme = noun_lexeme(noun) or next
        noun_in = ->(k) { k == kase ? tokens[i]["form"] : (inflector.noun_forms(lexeme, k, "sg").first.first rescue nil) }
        phrase = lambda do |k, g|
          d = det_forms(det["lemma"], dtype, k, g, paradigms).first or return nil
          d = d.capitalize if det["form"].to_s.match?(/\A[[:upper:]]/)
          (n = noun_in.call(k)) && "#{d} #{n}"
        end
        right = "#{det["form"]} #{tokens[i]["form"]}"
        other_case = (%w[akk dat nom gen] - [ kase ]).map { |k| [ phrase.call(k, gn), k ] }.find { |x, _| x && !x.split.first.casecmp?(det["form"]) }
        genders = (%w[m f n] - [ gn ]).filter_map { |g| (x = phrase.call(kase, g)) && !x.split.first.casecmp?(det["form"]) && [ x, g ] }
        pool = ([ [ right, kase, nil ], (other_case && [ other_case[0], other_case[1], nil ]) ] + genders.map { |x, g| [ x, kase, g ] }).compact.uniq { |x, _, _| x.downcase }
        next if pool.size < 3

        shown = words.each_with_index.filter_map { |w, j| j == i - 1 ? "___" : (j == i ? nil : w) }.join(" ")
        sentence = [ ex.sentence_before, shown, ex.sentence_after ].join(" ").gsub(/\s+([.,!?;:])/, '\1').squeeze(" ").strip
        next if exclude.include?(sentence)

        return { "format" => "pron", "lemma" => noun, "noun" => noun, "det" => det["form"], "gn" => gn, "case" => kase, "form_case" => kase,
                 "klass" => kase, "sentence" => sentence, "form" => right, "options" => pool.map(&:first).shuffle(random: rng),
                 "cases" => pool.to_h { |x, k, _| [ x, k ] }, "phrase_cases" => pool.to_h { |x, k, _| [ x, k ] },
                 "phrase_genders" => pool.select { |_, _, g| g }.to_h { |x, _, g| [ x, g ] }, "no_hint" => true, "why" => ex.trigger_text_de.presence,
                 "full" => sentence.sub("___", right), "result" => nil, "answer" => nil }
      end
      nil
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
      f = Array(t["facets"]).first || {}

      # the three wrong endings that compete hardest (another gender, another article type, another case), not a fixed list: with
      # e/en/er/es offered for "komplett__ Chaos", -es was the only neuter ending and could be guessed (owner, 2026-12-13)
      options = ([ ending ] + competing_endings(f["decl"], f["case"], f["gn"], ending).first(3)).map { |e| stem + e }.sort
      # Everything in the phrase that gives the case away goes into the gap: the article in front ("an den ___ Schrank" can only be
      # Akkusativ), further adjectives and the noun with its own ending (hohen Stress-es is Genitiv). The choices are whole phrases: the
      # phrase of the other cases (der neue Schrank / dem neuen Schrank) and the right article with a wrong ending (den neue Schrank).
      # Owner, 2026-12-13: "add all the parts that could make you guess in the card, and yes this sometimes means more than one word";
      # "same here, I could tell from the s at the end of Stress this was Genitiv".
      phrase = np_phrases(tokens, slot, stem, f)
      if phrase
        open_from, open_to, form, options = phrase[:from], phrase[:to], phrase[:right], phrase[:options]
      else
        open_from = open_to = slot
      end

      shown = words.each_with_index.filter_map { |w, i| i == open_from ? "___" : (i.between?(open_from, open_to) ? nil : w) }.join(" ")
      sentence = [ ex.sentence_before, shown, ex.sentence_after ].join(" ").gsub(/\s+([.,!?;:])/, '\1').squeeze(" ").strip
      { "why" => why(ex, f["case"]), "format" => "adj", "lemma" => key, "word" => t["lemma"], "sentence" => sentence, "form" => form, "ending" => ending,
        "det" => phrase && phrase[:det], "adj_index" => phrase ? slot - open_from : 0, "phrase_cases" => phrase && phrase[:cases],
        "phrase_genders" => phrase && phrase[:genders].presence,
        # the base form of every word in the gap ("schön, Wetter"), as the hint: the noun is in the gap too (owner, 2026-12-13)
        "hint" => (open_from..open_to).map { |i| tokens[i]["lemma"].presence || words[i] }.join(", "),
        "det_lemma" => (phrase && phrase[:det] ? tokens[slot - 1]["lemma"] : nil),
        "det_type" => (phrase && phrase[:det] ? Array(tokens[slot - 1]["facets"]).first&.dig("det_type") : nil),
        "options" => options, "full" => sentence.sub("___", form),
        "case" => f["case"], "gn" => f["gn"], "decl" => f["decl"], "noun" => ex.head_lemma, "trigger" => (ex.trigger_key if why(ex, f["case"])),
        "result" => nil, "answer" => nil }
    end

    CASES = %w[nom akk dat gen].freeze

    # einige / viele / wenige / mehrere ... are not articles: they take the strong ending themselves and the adjective takes the SAME one
    # (einige frische Produkte). alle / beide work like "die" and are not in this list (alle frischen Produkte).
    QUANTIFIERS = %w[einige viele wenige mehrere andere einzelne zahlreiche etliche verschiedene].freeze

    def quantifier_forms(q) = [ q, q.delete_suffix("e") + "en", q.delete_suffix("e") + "er", q.delete_suffix("e") + "em" ]

    # The quantifier right in front of the gap ("viele ___"), or nil.
    def quantifier(card)
      return nil unless card["decl"] == "strong"

      before = card["sentence"].to_s.split("___").first.to_s.split(/\s+/).last.to_s.downcase
      QUANTIFIERS.find { |q| quantifier_forms(q).include?(before) } && before
    end

    # What exactly went wrong in a wrong adjective card, as the [kind, lemma] of word memory to practise (owner, 2026-12-13: "design
    # exercises to practise the very specific failure, not only the generic case/gender; drill it on the adjective or the determiner or
    # else"):
    #   the phrase of another case ("dem neuen Schrank" after an + Wohin?) -> the verb / preposition that asks for the case
    #   an ending right for another gender ("gutes Musik")               -> the noun's gender
    #   "viele alten Freunde": the ending after "die", read into viele     -> quantifier sentences of that case ("q:akk")
    #   any other wrong ending                                             -> the ending itself: this card's key, same-rule sentences
    def focus(card, answer)
      # the noun's plural -n in the wrong case: plural phrases in every case (plural_n_card)
      return [ "adj", "habit:pl-n" ] if plural_n_slip?(card, answer)

      # genitive m/n without article answered with the dative's -em or the article's -es (kaltem Wasser, kaltes Wassers): the genitive
      # exception, practised against the dative in a pair (ContrastCards.gen_dat_card), the preposition aside
      if ContrastCards.gen_exception?(card["decl"], card["case"], card["gn"]) && %w[em es].include?(answer_ending(card, answer))
        return [ "adj", ContrastCards.key_for(card["decl"], card["case"], card["gn"]) ]
      end

      # "des neues Hauses" (the article's -es copied in the genitive m/n, with or without article): the genitive pair
      if card["case"] == "gen" && ContrastCards::GEN_GENDERS.include?(card["gn"]) && answer_ending(card, answer) == "es"
        return [ "adj", "pair:strong-strong:gen:#{card["gn"]}" ]
      end

      if (slip = case_slip(card, answer)) then slip
      elsif (noun = gender_slip(card, answer)) then [ "gender", noun ]
      # the right article, the ending of another case of it ("der neue Kollegin" for the Dativ, "kalter Kaffee" for the Akkusativ)
      elsif (cp = ContrastCards.case_pair_key(card["decl"], card["case"], card["gn"], answer_ending(card, answer)))
        [ "adj", cp ]
      elsif !card.dig("phrase_genders", answer) && declension_slip_answer?(card, answer) && (pair = ContrastCards.key_for(card["decl"], card["case"], card["gn"]))
        [ "adj", pair ] # "ein müde Mann": the look-alike pair side by side (Learning::ContrastCards)
      elsif quantifier(card) && declension_slip_answer?(card, answer) then [ "adj", "q:#{card["case"]}" ]
      elsif (sc = strong_copy_key(card["decl"], card["case"], card["gn"], answer_ending(card, answer))) then [ "adj", sc ]
      else [ "adj", card["lemma"] ]
      end
    end

    # Which wrong beliefs could give this ending (owner, 2026-12-13: "Mit kalten Milch: I thought masculine Dativ with an adjective is
    # -en"; one ending often fits several beliefs, so the quiz asks before it decides):
    #   gender: the ending of another gender in this case (any article type: der kalten Kaffee)
    #   case:   the ending of another case in this gender and article type
    #   decl:   the ending of another article type in this case and gender (der kalten Milch: -en after the article)
    # A picked article settles gender and case: then only decl is left. Empty for a right answer.
    def hypotheses(card, answer)
      return {} if answer == card["form"]

      paradigms = Grammar::Registry.current.paradigms
      decl, kase, gn = card.values_at("decl", "case", "gn")
      det_known = card["det"].present? && answer.to_s.split.first.to_s.casecmp?(card["det"].to_s)
      return {} if noun_slip?(card, answer) # the noun's form only: not a case, gender or ending belief
      return { case: true } if (k = phrase_case(card, answer)) && k != kase && !only_ending_differs?(card, answer)
      return { gender: true } if card.dig("phrase_genders", answer)

      stem = adj_part(card["form"], card).delete_suffix(card["ending"].to_s)
      e = adj_part(answer, card).delete_prefix(stem)
      decls = %w[strong weak mixed]
      {
        gender: !det_known && gn != "pl" && (%w[m f n] - [ gn ]).any? { |g| decls.any? { |d| paradigms.adj_ending(d, kase, g) == e } },
        case: !det_known && (CASES - [ kase ]).any? { |k| paradigms.adj_ending(decl, k, gn) == e },
        decl: (decls - [ decl ]).any? { |d| paradigms.adj_ending(d, kase, gn) == e }
      }.select { |_, v| v }
    end

    # "-en" picked where the right ending is another: the most frequent ending used as a default (all learners do it).
    def en_habit?(card, answer)
      stem = adj_part(card["form"], card).delete_suffix(card["ending"].to_s)
      adj_part(answer, card).delete_prefix(stem) == "en" && card["ending"] != "en"
    end

    # The picked phrase has the right article and noun: only the adjective's ending is off.
    def only_ending_differs?(card, answer)
      want = card["form"].to_s.split
      got = answer.to_s.split
      i = card["adj_index"].to_i
      want.size == got.size && want.each_index.all? { |j| j == i || want[j].casecmp?(got[j]) }
    end

    # Article and adjective right, only the noun's form off ("technischer Problemen" for "technischer Probleme": the case was right,
    # the Dativ-plural -n was put on the noun; owner, 2026-12-13: "I got the case right but you miscategorised the ending on the noun").
    def noun_slip?(card, answer)
      want = card["form"].to_s.split
      got = answer.to_s.split
      return false unless want.size == got.size && want.size > card["adj_index"].to_i + 1

      last = want.size - 1
      !want[last].casecmp?(got[last]) && want.each_index.all? { |j| j == last || want[j].casecmp?(got[j]) }
    end

    def declension_slip_answer?(card, answer)
      return false if noun_slip?(card, answer)
      return false if (k = phrase_case(card, answer)) && k != card["case"] && !only_ending_differs?(card, answer)
      return false if card.dig("phrase_genders", answer)

      stem = adj_part(card["form"], card).delete_suffix(card["ending"].to_s)
      declension_slip?(card, adj_part(answer, card).delete_prefix(stem), Grammar::Registry.current.paradigms)
    end

    # A card for "q:<case>": a sentence with einige / viele / mehrere ... in front of a plural adjective of that case, a different
    # The noun's Dativ-plural -n put on another case ("voller Äpfeln", "die neuen Kollegen" right but "technischer Problemen"): practised as
    # plural phrase cards in every case, mixed, so the learner decides each time whether the noun takes -n (memory key "habit:pl-n";
    # owner, 2026-12-18: "this is really a failure of knowing the plural, is it going to be trained?"). The phrase choices already hold
    # the forms with and without -n.
    def plural_n_card(rng: Random.new, exclude: [])
      cases = %w[nom akk gen dat dat].shuffle(random: rng) # the Dativ (the only case with -n) a little more often
      cases.each do |kase|
        %w[strong weak mixed].shuffle(random: rng).each do |decl|
          DeclIndex.sample(decl, kase, "pl", rng: rng, limit: 120).each do |id, _|
            ex = Exercise.servable.find_by(id: id) or next
            slot = adj_slot(ex) or next
            card = card_for(key(ex, slot)) or next
            next if exclude.include?(card["sentence"])
            nouns = Array(card["options"]).map { |o| o.to_s.split.last.to_s }.uniq
            next unless nouns.any? { |w| nouns.include?("#{w}n") } # the choices show the noun with and without -n

            return card.merge("lemma" => "habit:pl-n")
          end
        end
      end
      nil
    end

    # The noun alone off by the Dativ-plural -n ("Äpfeln" for "Äpfel", "Problemen" for "Probleme").
    def plural_n_slip?(card, answer)
      return false unless card["gn"] == "pl" && noun_slip?(card, answer)

      want = card["form"].to_s.split.last.to_s
      got = answer.to_s.split.last.to_s
      (card["case"] != "dat" && got.casecmp?("#{want}n")) || (card["case"] == "dat" && want.casecmp?("#{got}n"))
    end

    # one each time (seed sentences first). nil when the bank has none.
    def quantifier_card(key, rng: Random.new, exclude: [])
      kase = key.to_s.split(":", 2).last
      return nil unless CASES.include?(kase)

      forms = QUANTIFIERS.flat_map { |q| quantifier_forms(q) }
      scope = Exercise.where(id: DeclIndex.ids("strong", kase, "pl").map(&:first).first(20_000))
      like = forms.map { "LOWER(sentence_before) LIKE ? OR LOWER(sentence_before) = ?" }.join(" OR ")
      ids = scope.where(like, *forms.flat_map { |f| [ "% #{f}", f ] }).limit(300).pluck(:id, :source)
      ids = ids.sort_by { |_, src| [ src == "seed" ? 0 : 1, rng.rand ] }.map(&:first)
      ids.first(40).each do |id|
        ex = Exercise.servable.find_by(id: id) or next
        slot = adj_slot(ex) or next
        next unless slot.zero? # the quantifier is the last word before the gap
        card = card_for(key(ex, slot)) or next
        next unless quantifier(card) && !exclude.include?(card["sentence"])

        return card.merge("lemma" => key)
      end
      nil
    end


    # Forms of the determiner (der / ein / kein / mein / dieser ...) for a case and gender, [] when unknown.
    def det_forms(lemma, det_type, kase, gn, paradigms = Grammar::Registry.current.paradigms)
      if det_type.present? && paradigms.article_lemma(det_type) == lemma then paradigms.article_forms(det_type, kase, gn)
      elsif lemma == "kein" then paradigms.article_forms("neg", kase, gn)
      elsif lemma == "ein" then paradigms.article_forms("indef", kase, gn)
      elsif lemma == "der" then paradigms.article_forms("def", kase, gn)
      elsif paradigms.possessive_lemmas.include?(lemma) then paradigms.possessive_forms(lemma, kase, gn)
      elsif paradigms.demonstrative_lemmas.include?(lemma) then paradigms.demonstrative_forms(lemma, kase, gn)
      else []
      end
    end

    # The other endings of a cell, the hardest rival first: the ending of another gender in the same case and declension (a gender
    # slip), of another article type (der/ein/none: a declension slip), of another case; endings that are none of these last.
    def competing_endings(decl, kase, gn, own)
      paradigms = Grammar::Registry.current.paradigms
      score = Hash.new(0)
      (%w[m f n pl] - [ gn ]).each { |g| (e = paradigms.adj_ending(decl, kase, g)) && score[e] += 3 }
      (%w[strong weak mixed] - [ decl ]).each { |d| (e = paradigms.adj_ending(d, kase, gn)) && score[e] += 3 }
      (CASES - [ kase ]).each { |k| (e = paradigms.adj_ending(decl, k, gn)) && score[e] += 1 }
      (%w[e en er es em] - [ own ]).sort_by { |e| [ -score[e], e ] }
    end

    # The case most often confused with each one, then the others.
    RIVAL_CASES = { "nom" => %w[akk dat gen], "akk" => %w[dat nom gen], "dat" => %w[akk nom gen], "gen" => %w[dat akk nom] }.freeze

    def rival_case_for(kase) = RIVAL_CASES.fetch(kase, CASES - [ kase ])

    # The whole noun phrase around the adjective, for each case: {from:, to:, right:, options:, det:} or nil when nothing next to the
    # adjective shows the case (no article, no noun that changes). Choices: the right phrase, the right article with a wrong ending, and
    # the phrases of other cases; four at most, no two alike.
    def np_phrases(tokens, slot, stem, facet)
      paradigms = Grammar::Registry.current.paradigms
      gn, decl, kase = facet["gn"], facet["decl"], facet["case"]
      return nil if gn.blank? || decl.blank? || kase.blank?

      from = slot
      det = nil
      if slot.positive? && tokens[slot - 1]["role"] == "det"
        det = tokens[slot - 1]
        from = slot - 1
      end
      to = slot
      to += 1 while tokens[to + 1] && tokens[to + 1]["role"] == "adj"
      noun = tokens[to + 1] && tokens[to + 1]["role"] == "noun" ? tokens[to + 1] : nil
      lexeme = noun && noun_lexeme(noun["lemma"])
      to += 1 if lexeme
      return nil if det.nil? && lexeme.nil?

      inflector = Grammar::Registry.current.inflector
      df = det && (Array(det["facets"]).first || {})
      build = lambda do |k, ending_override = nil, g = gn|
        parts = []
        if det
          d = det_forms(det["lemma"], df["det_type"], k, g, paradigms).first or return nil
          d = det["form"] if k == kase && g == gn # the sentence's own spelling (Der / der)
          d = d.capitalize if det["form"].to_s.match?(/\A[[:upper:]]/)
          parts << d
        end
        e = ending_override || paradigms.adj_ending(decl, k, g) or return nil
        (slot..(lexeme ? to - 1 : to)).each do |i|
          t = tokens[i]
          s = i == slot ? stem : t["form"].to_s.delete_suffix(ENDINGS.find { |x| t["form"].to_s.end_with?(x) }.to_s)
          parts << s + e
        end
        if lexeme
          nf = k == kase ? noun["form"] : (inflector.noun_forms(lexeme, k, gn == "pl" ? "pl" : "sg").first.first rescue nil)
          return nil if nf.nil?
          parts << nf
        end
        parts.join(" ")
      end

      right = build.call(kase) or return nil
      own = paradigms.adj_ending(decl, kase, gn)
      rival_ending = competing_endings(decl, kase, gn, own).find { |e| build.call(kase, e) && build.call(kase, e) != right }
      # The choices form a 2 x 2 square, so no word appears more often than another and none can be ruled out by its look (owner,
      # 2026-12-13: "look for other issues where the possible solutions give away the answer"): the right case and a rival case (its own
      # article / noun form) crossed with the right ending and a rival ending. Without an article or a noun that changes, the four
      # hardest endings.
      rival_case = rival_case_for(kase).find do |k|
        x = build.call(k)
        x && x.split.first(det ? 1 : 0) != right.split.first(det ? 1 : 0) || (x && !det && x.split.last != right.split.last)
      end
      # Every other card asks the gender instead of the case: the article of another gender in the same case ("diesen vollen Bahn"
      # next to "diese volle Bahn"), so the choices do not tell the noun's gender (owner, 2026-12-13: "I thought Bahn was masculine,
      # but from the choices I could tell it's feminine"). Which of the two a card asks is fixed by the noun and the case.
      # A singular card with an article asks the case AND the gender at once: three articles (right; another case of this gender;
      # this case of another gender) x two endings, six choices, each article twice and each ending three times. Two articles of one
      # gender gave the gender away ("der / die kaputte Steckdose": both feminine; owner, 2026-12-13).
      case_det = rival_case && build.call(rival_case)&.split&.first
      rival_gender = if det && gn != "pl"
                       (%w[m n f] - [ gn ]).find do |g|
                         (x = build.call(kase, nil, g)) && !x.split.first.casecmp?(right.split.first) && !x.split.first.casecmp?(case_det.to_s)
                       end
                     end
      genders = {}
      pool =
        if rival_gender && rival_case && rival_ending
          second = (o = paradigms.adj_ending(decl, rival_case, gn)) && o != own ? o : rival_ending
          g_own = build.call(kase, own, rival_gender)
          g_second = build.call(kase, second, rival_gender)
          genders = { g_own => rival_gender, g_second => rival_gender }
          [ [ right, kase ], [ build.call(kase, second), kase ], [ build.call(rival_case, own), rival_case ], [ build.call(rival_case, second), rival_case ],
            [ g_own, kase ], [ g_second, kase ] ]
        elsif rival_gender && rival_ending
          other_own = paradigms.adj_ending(decl, kase, rival_gender)
          second = other_own && other_own != own ? other_own : rival_ending
          g_right = build.call(kase, own, rival_gender)
          g_second = build.call(kase, second, rival_gender)
          genders = { g_right => rival_gender, g_second => rival_gender }
          [ [ right, kase ], [ build.call(kase, second), kase ], [ g_right, kase ], [ g_second, kase ] ]
        elsif rival_case && rival_ending
          # the two endings of the square: the rival case's own ending when it differs (hohen/hohem Stress-es), else the hardest rival
          second = (o = paradigms.adj_ending(decl, rival_case, gn)) && o != own ? o : rival_ending
          [ [ right, kase ], [ build.call(kase, second), kase ], [ build.call(rival_case, own), rival_case ], [ build.call(rival_case, second), rival_case ] ]
        else
          ([ [ right, kase ] ] + competing_endings(decl, kase, gn, own).filter_map { |e| (x = build.call(kase, e)) && [ x, kase ] })
        end
      pool = pool.select(&:first).uniq { |o, _| o.downcase }.first(6)
      return nil if pool.size < 2

      # one article per row of the grid (its two endings side by side), but the rows and the two cells in a row in a shuffled order
      # fixed by the noun and case: always "dem / der / des" from top to bottom was a pattern too (owner, 2026-12-13)
      order_rng = Random.new(Zlib.crc32("#{noun&.dig("lemma")}:#{kase}:#{stem}"))
      ordered = pool.map(&:first).group_by { |o| det ? o.split.first.downcase : o.split.last.downcase }.values
                    .map { |g| g.shuffle(random: order_rng) }.shuffle(random: order_rng).flatten
      { from: from, to: to, right: right, options: ordered, cases: pool.to_h, det: det && right.split.first,
        genders: genders.select { |o, _| pool.any? { |x, _| x == o } } }
    end

    def noun_lexeme(lemma)
      @noun_by_lemma ||= Grammar::Registry.current.inflector.lexicon.nouns.group_by(&:lemma).transform_values(&:first)
      @noun_by_lemma[lemma]
    end

    # The case the picked phrase belongs to ("dem neuen Schrank" is Dativ), nil for a one-word card.
    def phrase_case(card, answer) = card["phrase_cases"]&.dig(answer)

    # The adjective part of an answer ("dem neuen" -> "neuen"), so endings are compared the same way for one-word and phrase cards.
    def adj_part(answer, card = nil) = answer.to_s.split[card ? card["adj_index"].to_i : -1].to_s

    # the ending of the adjective in an answer ("kaltem Wasser" -> "em"), against the card's own stem
    # "ein neuem": after an article (der-/ein-word) the ending of the adjective WITHOUT article (strong) in some case: the belief that the
    # adjective must show the case even when the article already does (owner, 2026-12-19: "I mess up the weak/strong ending between Akk
    # and the other cases, you should detect this and create adequate exercises"). The contrast to practise: that case with and
    # without article side by side ("mit kaltem Wasser" / "mit dem kalten Wasser"), ContrastCards.key_for("strong", case, gn).
    # nil when the ending is not such a copy, or when it is also the article type's own ending somewhere (then it is a case or gender slip).
    def strong_copy_key(decl, kase, gn, ending)
      return nil unless %w[weak mixed].include?(decl.to_s) && ending.present?

      p = Grammar::Registry.current.paradigms
      cases = %w[nom akk dat gen]
      return nil if cases.any? { |c| p.adj_ending(decl, c, gn) == ending }

      strong = cases.select { |c| p.adj_ending("strong", c, gn) == ending }
      c = strong.include?(kase) ? kase : strong.first or return nil
      ContrastCards.key_for("strong", c, gn)
    end

    def answer_ending(card, answer)
      stem = adj_part(card["form"], card).delete_suffix(card["ending"].to_s)
      adj = adj_part(answer, card)
      adj.start_with?(stem) ? adj.delete_prefix(stem) : nil
    end

    # The noun whose GENDER the learner got wrong, when the picked ending is right for the case and declension but another gender
    # ("gutes Musik": -es is neuter Akkusativ, Musik is feminine; owner, 2026-12-07); nil when the ending is wrong for another reason.
    # [kind, lemma] of the verb / preposition whose CASE the learner missed, when the picked ending is right for the gender and declension
    # but another case ("starker Kaffee" after „trinken“: -er is the Nominativ; owner, 2026-12-07); nil otherwise or without a trigger.
    def case_slip(card, answer)
      kind, lemma = card["trigger"].to_s.split(":", 2)
      return nil unless %w[verb prep].include?(kind) && answer != card["form"]

      # the phrase of another case was picked ("dem neuen Schrank" after "an" + Wohin?); when the article and the noun are the right ones
      # and only the adjective's ending differs, the ending decides below (owner, 2026-12-13: "von neuen Mitbewohner: the mistake is the
      # ending, the case shouldn't be flagged")
      return nil if noun_slip?(card, answer)
      if (k = phrase_case(card, answer)) && k != card["case"] && !only_ending_differs?(card, answer)
        return [ kind, lemma ]
      end
      return nil if card.dig("phrase_genders", answer) # another gender's article: a gender slip, not a case one

      stem = adj_part(card["form"], card).delete_suffix(card["ending"].to_s)
      ending = adj_part(answer, card).delete_prefix(stem)
      paradigms = Grammar::Registry.current.paradigms
      return nil if declension_slip?(card, ending, paradigms)

      other = %w[nom akk dat gen].reject { |k| k == card["case"] }
      other.any? { |k| paradigms.adj_ending(card["decl"], k, card["gn"]) == ending } ? [ kind, lemma ] : nil
    end

    # The picked ending is right for the SAME case and gender with another kind of word in front: "viele alten Freunde" is the -en of
    # "die alten Freunde" (viele read like an article). That is a declension slip, not a case one (-en is also Dativ plural) nor a
    # gender one (owner, 2026-12-13: "how did you classify this error?").
    def declension_slip?(card, ending, paradigms)
      # the right ending is no slip at all ("den neuen Freunden": the case was wrong, the ending was the right one for -en)
      return false if ending == card["ending"].to_s

      (%w[strong weak mixed] - [ card["decl"].to_s ]).any? { |d| paradigms.adj_ending(d, card["case"], card["gn"]) == ending }
    end

    def gender_slip(card, answer)
      return nil if card["noun"].blank? || answer == card["form"]
      # a plural noun has no gender in the phrase: "zwei neuen Mitarbeiter" is a case or declension slip, never a gender one (owner, 2026-12-09)
      return nil if card["gn"] == "pl"
      # phrase cards offer the cases of ONE gender: the phrase of another case is a case slip, never a gender one; and with the right
      # article picked ("meinen gute Freund"), the article already says masculine: the wrong ending is the adjective's, not the gender
      # (owner, 2026-12-13: "you should be able to tell I made a mistake specifically on the adjective, but that I knew the case")
      return nil if (k = phrase_case(card, answer)) && k != card["case"]
      # the article of another gender ("diesen vollen Bahn"): the gender was the slip
      return card["noun"] if card.dig("phrase_genders", answer)
      return nil if card["det"].present? && answer.to_s.split.first.to_s.casecmp?(card["det"].to_s)

      stem = adj_part(card["form"], card).delete_suffix(card["ending"].to_s)
      ending = adj_part(answer, card).delete_prefix(stem)
      paradigms = Grammar::Registry.current.paradigms
      return nil if declension_slip?(card, ending, paradigms)

      others = %w[m f n].reject { |gn| gn == card["gn"] }
      others.any? { |gn| paradigms.adj_ending(card["decl"], card["case"], gn) == ending } ? card["noun"] : nil
    end
  end
end
