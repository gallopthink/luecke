module Learning
  # Look-alike adjective endings practised side by side (owner, 2026-12-13: "some errors come from not telling apart two similar but
  # different-looking cases: I got the adjective right in my head but forgot the ein-adjective-er rule; exercise them side by side").
  # Learning science: interleaving and direct comparison help most for categories that are easy to confuse (discriminative contrast,
  # Kornell & Bjork 2008; for L2 grammar, Pan et al. 2019/2024).
  #
  # A pair: the same case and gender, two article types whose adjective endings differ:
  #   weak  <-> mixed   der müde Mann / ein müder Mann  (Nominativ m, Nominativ/Akkusativ n: "ein" has no ending, the adjective shows it)
  #   weak  <-> strong  die alten Freunde / viele alte Freunde  (plural: after "die" -en, after viele/einige or no article the article's ending)
  # Memory key "pair:<decl>-<decl>:<case>:<gn>" (kind "adj"): a miss of either side (in the quiz or in a sentence) counts there, and the
  # quiz brings a pair card: both sentences at once, an ending to pick for each.
  module ContrastCards
    CASES = %w[nom akk dat gen].freeze
    # the plural without article in the Genitiv: "wegen hoher Preise", not "wegen vieler hoher Preise" (owner, 2026-12-13)
    QUANT = { "nom" => "viele", "akk" => "viele", "dat" => "vielen", "gen" => "" }.freeze
    INDEF_TYPES = %w[indef neg poss].freeze
    # pairs where one side is -en and the other is not: the practice for the "-en" default (memory key "habit:en")
    EN_PAIRS = %w[pair:strong-weak:dat:f pair:strong-weak:dat:m pair:strong-weak:nom:pl pair:strong-weak:akk:pl pair:strong-weak:gen:f
                  pair:mixed-weak:nom:m pair:mixed-weak:akk:n].freeze

    module_function

    def paradigms = Grammar::Registry.current.paradigms

    # The other article type whose ending differs in this cell, or nil (den neuen / einen neuen: the same -en, nothing to tell apart).
    def twin_decl(decl, kase, gn)
      # singular without article (mit kalter Milch) against the same after "der" (mit der kalten Milch): mass nouns only, the pair card
      # takes its sentences from mass-noun frames
      twin = if gn == "pl" then { "weak" => "strong", "strong" => "weak", "mixed" => "strong" }[decl]
             else { "weak" => "mixed", "mixed" => "weak", "strong" => "weak" }[decl]
             end
      return nil unless twin

      own = paradigms.adj_ending(decl, kase, gn)
      other = paradigms.adj_ending(twin, kase, gn)
      own && other && own != other ? twin : nil
    end

    # Genitive masculine / neuter without article: the one cell where the "no article -> the article's ending" rule does not hold
    # (kalten Wassers, not kaltes / kaltem): the noun's -s already shows the case. Practised against the dative of the same gender
    # (mit kaltem Wasser), the ending a learner reaches for (owner, 2026-12-13: "Abseits kalten Wassers … I need a comparison exercise
    # for the weak/strong thing in the genitive"). Key "pair:strong-strong:gen:<m|n>".
    GEN_GENDERS = %w[m n].freeze

    # Case look-alikes: the same article type, two cases whose endings get swapped (screened from the owner's record, 2026-12-13):
    #   weak / mixed feminine   die neue Kollegin  <-> der neuen Kollegin     (Nominativ / Akkusativ -e, Dativ / Genitiv -en)
    #   strong masculine        kalter Kaffee      <-> kalten Kaffee          (Nominativ -er, Akkusativ -en)
    #   strong plural           mit alten Freunden <-> trotz alter Freunde    (Dativ -en, Genitiv -er)
    # Key "pair:<decl>-<decl>:<case>+<case>:<gn>".
    CASE_PAIRS = [ %w[weak nom dat f], %w[mixed nom dat f], %w[strong nom akk m], %w[strong dat gen pl] ].freeze

    # The case pair a wrong ending belongs to: the right cell and the picked ending's cell are the two sides of one, or nil.
    def case_pair_key(decl, kase, gn, picked)
      CASE_PAIRS.each do |d, a, b, g|
        next unless d == decl && g == gn

        cases = d == "strong" ? [ a, b ] : (%w[nom akk].include?(kase) ? [ kase, "dat" ] : [ "nom", kase ])
        next unless cases.include?(kase)

        other = (cases - [ kase ]).first
        return "pair:#{d}-#{d}:#{cases.join("+")}:#{g}" if picked == paradigms.adj_ending(d, other, g)
      end
      nil
    end

    def gen_exception?(decl, kase, gn) = decl == "strong" && kase == "gen" && GEN_GENDERS.include?(gn)

    def key_for(decl, kase, gn)
      return "pair:strong-strong:gen:#{gn}" if gen_exception?(decl, kase, gn)

      twin = twin_decl(decl, kase, gn) or return nil
      "pair:#{[ decl, twin ].sort.join("-")}:#{kase}:#{gn}"
    end

    def parse(key)
      if (c = key.to_s.match(/\Apair:(\w+)-\1:(\w+)\+(\w+):(\w+)\z/))
        return { decls: [ c[1], c[1] ], case: c[2], cases: [ c[2], c[3] ], gn: c[4] }
      end
      m = key.to_s.match(/\Apair:(\w+)-(\w+):(\w+):(\w+)\z/) or return nil
      { decls: [ m[1], m[2] ], case: m[3], gn: m[4] }
    end

    # The determiner of the other side: der <-> ein (Akkusativ: den <-> einen); plural weak <-> viele.
    def twin_det(det_lemma, det_type, kase, gn, twin)
      if twin == "strong" then gn == "pl" ? QUANT[kase] : ""
      elsif twin == "mixed" then paradigms.article_forms("indef", kase, gn).first
      elsif twin == "weak" then paradigms.article_forms("def", kase, gn).first
      end
    end

    # "ein müder Mann <-> der müde Mann" for a wrong adjective card, or nil when its cell has no look-alike. [own, twin, reason key].
    def contrast_for(card)
      decl, kase, gn = card.values_at("decl", "case", "gn")
      return gen_contrast(card) if gen_exception?(decl, kase, gn)

      twin = twin_decl(decl, kase, gn) or return nil
      words = card["form"].to_s.split
      i = card["adj_index"].to_i
      adj = words[i] or return nil
      stem = adj.delete_suffix(card["ending"].to_s)
      noun = words.size > i + 1 ? words[i + 1..].join(" ") : card["noun"].to_s
      own_det = card["det"].presence || (AdjCards.quantifier(card) && QUANT[kase]) || (decl == "weak" ? paradigms.article_forms("def", kase, gn).first : nil)
      own_det = nil if decl == "strong" && gn != "pl" # "kalter Milch": no article
      own_det ||= paradigms.article_forms("indef", kase, gn).first if decl == "mixed"
      other_det = twin_det(card["det_lemma"], card["det_type"], kase, gn, twin)
      own = [ own_det, adj, noun ].compact.join(" ").strip
      other = [ other_det, stem + paradigms.adj_ending(twin, kase, gn).to_s, noun ].compact.join(" ").strip
      [ own, other, [ decl, twin ].sort.join("-") ]
    end

    # "kalten Wassers <-> kaltem Wasser" for a wrong genitive card without article. [own, dative, reason key].
    def gen_contrast(card)
      words = card["form"].to_s.split
      adj = words[card["adj_index"].to_i] or return nil
      stem = adj.delete_suffix(card["ending"].to_s)
      noun = card["noun"].presence or return nil
      [ "#{adj} #{words[card["adj_index"].to_i + 1] || noun}", "mit #{stem}em #{noun}", "strong-gen" ]
    end

    # A pair card for a key: one sentence of the bank, shown twice, once with each article type. nil when the bank has none.
    def card_for(key, rng: Random.new, exclude: [])
      spec = parse(key) or return nil
      return case_pair_card(spec[:decls].first, spec[:cases], spec[:gn], key, rng: rng, exclude: exclude) if spec[:cases]
      return gen_dat_card(spec[:gn], rng: rng, exclude: exclude) if spec[:decls].uniq == [ "strong" ] && spec[:case] == "gen"

      kase, gn = spec[:case], spec[:gn]
      spec[:decls].each do |base|
        # the sentence keeps its own article: weak (der/die) or mixed (ein-word) with a det token in front of the adjective; in the
        # singular a no-article sentence of a mass noun works the other way round (mit kalter Milch -> mit der kalten Milch)
        next if base == "strong" && gn == "pl"

        pattern = %("decl":"#{base}","case":"#{kase}","gn":"#{gn}")
        ids = Exercise.servable.where("CAST(token_info AS TEXT) LIKE ?", "%#{pattern}%").limit(300).pluck(:id, :source)
        ids.sort_by { |_, src| [ src == "seed" ? 0 : 1, rng.rand ] }.first(40).each do |id, _|
          card = from_exercise(Exercise.find(id), base, (spec[:decls] - [ base ]).first, key, rng: rng) or next
          next if exclude.include?(card["lines"].first["full"])

          return card
        end
      end
      nil
    end

    # Plural words in front of the adjective, by case (nom akk dat gen). Strong side: the adjective takes the article's ending itself;
    # weak side: they work like "die", so -en. A pair card takes one of each at random, so the same "viele / die" is not the cue every
    # time (owner, 2026-12-13: "this always shows viele; vary it with everything that takes each ending, thoroughly mixed").
    # Only words that keep the sentence's meaning ("meine / keine / wenige" changed it: "wegen meiner hohen Preise").
    PL_STRONG = { "viele" => %w[viele viele vielen vieler], "einige" => %w[einige einige einigen einiger],
                  "mehrere" => %w[mehrere mehrere mehreren mehrerer], "" => [ "", "", "", "" ] }.freeze
    PL_WEAK = { "die" => %w[die die den der], "alle" => %w[alle alle allen aller], "diese" => %w[diese diese diesen dieser] }.freeze

    def plural_det(table, kase, rng)
      i = CASES.index(kase) or return nil
      table.values.map { |forms| forms[i] }.compact.uniq.sample(random: rng)
    end

    def from_exercise(ex, decl, twin, key, rng: Random.new)
      tokens = Array(ex.token_info)
      slot = AdjCards.adj_slot(ex) or return nil
      return nil unless tokens[slot + 1]&.dig("role") == "noun"
      return from_bare(ex, tokens, slot, decl, twin, key) if decl == "strong"
      return nil unless slot.positive? && tokens[slot - 1]["role"] == "det"

      det = tokens[slot - 1]
      dtype = Array(det["facets"]).first&.dig("det_type")
      return nil unless dtype == "def" || INDEF_TYPES.include?(dtype)

      f = Array(tokens[slot]["facets"]).first || {}
      kase, gn = f["case"], f["gn"]
      words = Array(ex.answers).first.to_s.split
      return nil unless words.size == tokens.size

      adj = tokens[slot]["form"].to_s
      ending = AdjCards::ENDINGS.find { |e| adj.end_with?(e) } or return nil
      stem = adj.delete_suffix(ending)
      return nil if twin == "strong" && gn != "pl" && !(ex.frame_id.to_s.include?(".mass.") && ex.sentence_before.present?)
      other_det = twin_det(det["lemma"], dtype, kase, gn, twin) or return nil
      own_det = det["form"].to_s
      if gn == "pl" && twin == "strong"
        own_det = plural_det(PL_WEAK, kase, rng) || own_det
        other_det = plural_det(PL_STRONG, kase, rng) || other_det
        own_det = own_det.capitalize if det["form"].to_s.match?(/\A[[:upper:]]/)
      end
      other_det = other_det.capitalize if det["form"].to_s.match?(/\A[[:upper:]]/)
      other_ending = paradigms.adj_ending(twin, kase, gn) or return nil
      # one set of endings for both sentences, so the choices themselves say nothing about which is which
      shared = ([ ending, other_ending ] + AdjCards.competing_endings(decl, kase, gn, ending)).uniq.first(4).map { |e| stem + e }.sort
      line = lambda do |det_form, end_form, line_decl|
        shown = words.each_with_index.filter_map { |w, i| i == slot ? "___" : (i == slot - 1 ? det_form.presence : w) }.join(" ")
        sentence = [ ex.sentence_before, shown, ex.sentence_after ].join(" ").gsub(/\s+([.,!?;:])/, '\1').squeeze(" ").strip
        form = stem + end_form
        { "sentence" => sentence, "form" => form, "ending" => end_form, "decl" => line_decl, "det" => det_form,
          "options" => shared, "full" => sentence.sub("___", form) }
      end
      lines = [ line.call(own_det, ending, decl), line.call(other_det, other_ending, twin) ]
      lines.reverse! if rng.rand(2).zero? # which comes first is not a cue
      { "format" => "pair", "drill_kind" => "adj", "lemma" => key, "word" => tokens[slot]["lemma"], "case" => kase, "gn" => gn,
        "lines" => lines, "result" => nil, "answer" => nil, "new" => false }
    end

    # A singular no-article sentence of a mass noun ("Mit kalter Milch kochen wir") and the same with "der" (mit der kalten Milch).
    def from_bare(ex, tokens, slot, decl, twin, key)
      return nil unless twin == "weak" && ex.frame_id.to_s.include?(".mass.") && ex.sentence_before.present?
      return nil if slot.positive? && tokens[slot - 1]["role"] == "det"

      f = Array(tokens[slot]["facets"]).first || {}
      kase, gn = f["case"], f["gn"]
      return nil if gn == "pl"

      words = Array(ex.answers).first.to_s.split
      return nil unless words.size == tokens.size

      adj = tokens[slot]["form"].to_s
      ending = AdjCards::ENDINGS.find { |e| adj.end_with?(e) } or return nil
      stem = adj.delete_suffix(ending)
      article = paradigms.article_forms("def", kase, gn).first or return nil
      other_ending = paradigms.adj_ending("weak", kase, gn) or return nil
      shared = ([ ending, other_ending ] + AdjCards.competing_endings(decl, kase, gn, ending)).uniq.first(4).map { |e| stem + e }.sort
      line = lambda do |with_article, end_form, line_decl|
        shown = words.each_with_index.flat_map { |w, i| i == slot ? [ (article if with_article), "___" ].compact : [ w ] }.join(" ")
        sentence = [ ex.sentence_before, shown, ex.sentence_after ].join(" ").gsub(/\s+([.,!?;:])/, '\1').squeeze(" ").strip
        { "sentence" => sentence, "form" => stem + end_form, "ending" => end_form, "decl" => line_decl, "det" => (article if with_article),
          "options" => shared, "full" => sentence.sub("___", stem + end_form) }
      end
      lines = [ line.call(false, ending, decl), line.call(true, other_ending, "weak") ]
      lines.reverse! if Zlib.crc32(ex.public_id).odd?
      { "format" => "pair", "drill_kind" => "adj", "lemma" => key, "word" => tokens[slot]["lemma"], "case" => kase, "gn" => gn,
        "lines" => lines, "result" => nil, "answer" => nil, "new" => false }
    end

    # Two bank sentences without article, same gender: a genitive (abseits kalten Wassers) and a dative (mit kaltem Wasser). Unlike the
    # other pairs the cue is not the article but the noun: Wassers (-s, genitive) against Wasser.
    def gen_dat_card(gn, rng: Random.new, exclude: [])
      gen = bare_line(gn, "gen", rng, exclude) or return nil
      dat = bare_line(gn, "dat", rng, exclude + [ gen["full"] ]) or return nil
      lines = [ gen, dat ]
      lines.reverse! if rng.rand(2).zero? # which comes first is not a cue
      { "format" => "pair", "drill_kind" => "adj", "lemma" => "pair:strong-strong:gen:#{gn}", "word" => gen["word"], "case" => "gen", "gn" => gn,
        "kind" => "gen-dat", "lines" => lines, "result" => nil, "answer" => nil, "new" => false }
    end

    # Two bank sentences of one article type in the two cases of a case pair, each with its own adjective and the same four endings.
    def case_pair_card(decl, cases, gn, key, rng: Random.new, exclude: [])
      first = cell_line(decl, cases[0], gn, rng, exclude) or return nil
      second = cell_line(decl, cases[1], gn, rng, exclude + [ first["full"] ]) or return nil
      lines = [ first, second ]
      lines.reverse! if rng.rand(2).zero?
      { "format" => "pair", "drill_kind" => "adj", "lemma" => key, "word" => first["word"], "case" => cases[0], "gn" => gn,
        "kind" => "case", "lines" => lines, "result" => nil, "answer" => nil, "new" => false }
    end

    def cell_line(decl, kase, gn, rng, exclude)
      pattern = %("decl":"#{decl}","case":"#{kase}","gn":"#{gn}")
      ids = Exercise.servable.where("CAST(token_info AS TEXT) LIKE ?", "%#{pattern}%").limit(300).pluck(:id, :source)
      ids.sort_by { |_, src| [ src == "seed" ? 0 : 1, rng.rand ] }.first(40).each do |id, _|
        ex = Exercise.find(id)
        tokens = Array(ex.token_info)
        slot = AdjCards.adj_slot(ex) or next
        next unless tokens[slot + 1]&.dig("role") == "noun"

        has_det = slot.positive? && tokens[slot - 1]["role"] == "det"
        next if decl != "strong" && !has_det
        next if decl == "strong" && has_det

        words = Array(ex.answers).first.to_s.split
        next unless words.size == tokens.size

        adj = tokens[slot]["form"].to_s
        ending = AdjCards::ENDINGS.find { |e| adj.end_with?(e) } or next
        next unless ending == paradigms.adj_ending(decl, kase, gn)

        stem = adj.delete_suffix(ending)
        shown = words.each_with_index.map { |w, i| i == slot ? "___" : w }.join(" ")
        sentence = [ ex.sentence_before, shown, ex.sentence_after ].join(" ").gsub(/\s+([.,!?;:])/, '\1').squeeze(" ").strip
        full = sentence.sub("___", adj)
        next if exclude.include?(full)

        others = %w[e en er es em].map { |e| stem + e } - [ adj ]
        rival = stem + paradigms.adj_ending(decl, (%w[nom akk dat gen] - [ kase ]).find { |k| paradigms.adj_ending(decl, k, gn) != ending }.to_s, gn).to_s
        options = ([ adj, rival ] + others).uniq.first(4).sort
        return { "sentence" => sentence, "form" => adj, "ending" => ending, "decl" => decl, "case" => kase,
                 "det" => (words[slot - 1] if has_det), "noun_cue" => (tokens[slot + 1]["form"].to_s unless has_det),
                 "options" => options, "full" => full, "word" => tokens[slot]["lemma"] }
      end
      nil
    end

    def bare_line(gn, kase, rng, exclude)
      pattern = %("decl":"strong","case":"#{kase}","gn":"#{gn}")
      ids = Exercise.servable.where("CAST(token_info AS TEXT) LIKE ?", "%#{pattern}%").limit(300).pluck(:id, :source)
      ids.sort_by { |_, src| [ src == "seed" ? 0 : 1, rng.rand ] }.first(40).each do |id, _|
        ex = Exercise.find(id)
        tokens = Array(ex.token_info)
        slot = AdjCards.adj_slot(ex) or next
        next unless tokens[slot + 1]&.dig("role") == "noun" && !(slot.positive? && tokens[slot - 1]["role"] == "det")
        next if AdjCards.quantifier({ "decl" => "strong", "sentence" => tokens.first(slot).map { |t| t["form"] }.join(" ") + " ___" })

        words = Array(ex.answers).first.to_s.split
        next unless words.size == tokens.size

        adj = tokens[slot]["form"].to_s
        ending = AdjCards::ENDINGS.find { |e| adj.end_with?(e) } or next
        next unless ending == paradigms.adj_ending("strong", kase, gn)

        stem = adj.delete_suffix(ending)
        shown = words.each_with_index.map { |w, i| i == slot ? "___" : w }.join(" ")
        sentence = [ ex.sentence_before, shown, ex.sentence_after ].join(" ").gsub(/\s+([.,!?;:])/, '\1').squeeze(" ").strip
        full = sentence.sub("___", adj)
        next if exclude.include?(full)

        return { "sentence" => sentence, "form" => adj, "ending" => ending, "decl" => "strong", "case" => kase, "det" => nil,
                 "noun_cue" => tokens[slot + 1]["form"].to_s, "options" => %w[en em es er].map { |e| stem + e }, "full" => full,
                 "word" => tokens[slot]["lemma"] }
      end
      nil
    end

    # One side of a pair, alone: an ordinary adjective card of either cell, nothing on screen saying "look-alike" (owner, 2026-12-13: "the
    # side by side helps at first, but then it's a Pavlovian reflex: I know there is a comparison so I know it's the weak/strong thing;
    # drill them apart so the answer comes in isolation"). The quiz serves this once the pair itself came out right; a miss brings the
    # pair back. The card keeps its own memory key and carries the pair's in "pair_key".
    def solo_card(key, rng: Random.new, exclude: [])
      spec = parse(key) or return nil
      cells = if spec[:cases] then spec[:cases].map { |k| [ spec[:decls].first, k ] }
              elsif spec[:decls].uniq == [ "strong" ] then [ [ "strong", "gen" ], [ "strong", "dat" ] ]
              else spec[:decls].map { |d| [ d, spec[:case] ] }
              end
      cells.shuffle(random: rng).each do |decl, kase|
        card = cell_card(decl, kase, spec[:gn], rng, exclude) or next
        return card.merge("pair_key" => key, "solo" => true)
      end
      nil
    end

    # Both sides of a pair as two ordinary cards, one after the other, each from its own sentence (the step between the side-by-side card
    # and one side alone). Each card keeps its own key and carries the pair's in "pair_key".
    def sequence_cards(key, rng: Random.new, exclude: [])
      spec = parse(key) or return nil
      cells = if spec[:cases] then spec[:cases].map { |k| [ spec[:decls].first, k ] }
              elsif spec[:decls].uniq == [ "strong" ] then [ [ "strong", "gen" ], [ "strong", "dat" ] ]
              else spec[:decls].map { |d| [ d, spec[:case] ] }
              end
      taken = exclude.dup
      cards = cells.shuffle(random: rng).map do |decl, kase|
        c = cell_card(decl, kase, spec[:gn], rng, taken) or return nil
        taken << c["sentence"]
        c.merge("pair_key" => key, "solo" => true)
      end
      cards
    end

    def cell_card(decl, kase, gn, rng, exclude)
      pattern = %("decl":"#{decl}","case":"#{kase}","gn":"#{gn}")
      ids = Exercise.servable.where("CAST(token_info AS TEXT) LIKE ?", "%#{pattern}%").limit(200).pluck(:id)
      ids.shuffle(random: rng).first(30).each do |id|
        ex = Exercise.find(id)
        slot = AdjCards.adj_slot(ex) or next
        card = AdjCards.card_for(AdjCards.key(ex, slot)) or next
        next unless card.values_at("decl", "case", "gn") == [ decl, kase, gn ] && !exclude.include?(card["sentence"]) && !exclude.include?(card["form"])

        return card
      end
      nil
    end

    # [correct, per-line results] for "picked1|picked2".
    def grade(card, answer)
      picks = answer.to_s.split("|", -1)
      return nil unless picks.size == 2 && card["lines"].each_with_index.all? { |l, i| l["options"].include?(picks[i]) }

      oks = card["lines"].each_with_index.map { |l, i| picks[i] == l["form"] }
      [ oks.all?, oks ]
    end
  end
end
