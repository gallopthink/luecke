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
    QUANT = { "nom" => "viele", "akk" => "viele", "dat" => "vielen", "gen" => "vieler" }.freeze
    INDEF_TYPES = %w[indef neg poss].freeze

    module_function

    def paradigms = Grammar::Registry.current.paradigms

    # The other article type whose ending differs in this cell, or nil (den neuen / einen neuen: the same -en, nothing to tell apart).
    def twin_decl(decl, kase, gn)
      twin = if gn == "pl" then { "weak" => "strong", "strong" => "weak", "mixed" => "strong" }[decl]
             else { "weak" => "mixed", "mixed" => "weak" }[decl]
             end
      return nil unless twin

      own = paradigms.adj_ending(decl, kase, gn)
      other = paradigms.adj_ending(twin, kase, gn)
      own && other && own != other ? twin : nil
    end

    def key_for(decl, kase, gn)
      twin = twin_decl(decl, kase, gn) or return nil
      "pair:#{[ decl, twin ].sort.join("-")}:#{kase}:#{gn}"
    end

    def parse(key)
      m = key.to_s.match(/\Apair:(\w+)-(\w+):(\w+):(\w+)\z/) or return nil
      { decls: [ m[1], m[2] ], case: m[3], gn: m[4] }
    end

    # The determiner of the other side: der <-> ein (Akkusativ: den <-> einen); plural weak <-> viele.
    def twin_det(det_lemma, det_type, kase, gn, twin)
      if twin == "strong" then QUANT[kase]
      elsif twin == "mixed" then paradigms.article_forms("indef", kase, gn).first
      elsif twin == "weak" then paradigms.article_forms("def", kase, gn).first
      end
    end

    # "ein müder Mann <-> der müde Mann" for a wrong adjective card, or nil when its cell has no look-alike. [own, twin, reason key].
    def contrast_for(card)
      decl, kase, gn = card.values_at("decl", "case", "gn")
      twin = twin_decl(decl, kase, gn) or return nil
      words = card["form"].to_s.split
      i = card["adj_index"].to_i
      adj = words[i] or return nil
      stem = adj.delete_suffix(card["ending"].to_s)
      noun = words.size > i + 1 ? words[i + 1..].join(" ") : card["noun"].to_s
      own_det = card["det"].presence || (AdjCards.quantifier(card) && QUANT[kase]) || (decl == "weak" ? paradigms.article_forms("def", kase, gn).first : nil)
      own_det ||= paradigms.article_forms("indef", kase, gn).first if decl == "mixed"
      other_det = twin_det(card["det_lemma"], card["det_type"], kase, gn, twin)
      own = [ own_det, adj, noun ].compact.join(" ").strip
      other = [ other_det, stem + paradigms.adj_ending(twin, kase, gn).to_s, noun ].compact.join(" ").strip
      [ own, other, [ decl, twin ].sort.join("-") ]
    end

    # A pair card for a key: one sentence of the bank, shown twice, once with each article type. nil when the bank has none.
    def card_for(key, rng: Random.new, exclude: [])
      spec = parse(key) or return nil
      kase, gn = spec[:case], spec[:gn]
      spec[:decls].each do |base|
        # the sentence keeps its own article: weak (der/die) or mixed (ein-word) with a det token in front of the adjective
        next if base == "strong"

        pattern = %("decl":"#{base}","case":"#{kase}","gn":"#{gn}")
        ids = Exercise.servable.where("CAST(token_info AS TEXT) LIKE ?", "%#{pattern}%").limit(300).pluck(:id, :source)
        ids.sort_by { |_, src| [ src == "seed" ? 0 : 1, rng.rand ] }.first(40).each do |id, _|
          card = from_exercise(Exercise.find(id), base, (spec[:decls] - [ base ]).first, key) or next
          next if exclude.include?(card["lines"].first["full"])

          return card
        end
      end
      nil
    end

    def from_exercise(ex, decl, twin, key)
      tokens = Array(ex.token_info)
      slot = AdjCards.adj_slot(ex) or return nil
      return nil unless slot.positive? && tokens[slot - 1]["role"] == "det" && tokens[slot + 1]&.dig("role") == "noun"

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
      other_det = twin_det(det["lemma"], dtype, kase, gn, twin) or return nil
      other_det = other_det.capitalize if det["form"].to_s.match?(/\A[[:upper:]]/)
      other_ending = paradigms.adj_ending(twin, kase, gn) or return nil
      # one set of endings for both sentences, so the choices themselves say nothing about which is which
      shared = ([ ending, other_ending ] + AdjCards.competing_endings(decl, kase, gn, ending)).uniq.first(4).map { |e| stem + e }.sort
      line = lambda do |det_form, end_form, line_decl|
        shown = words.each_with_index.map { |w, i| i == slot ? "___" : (i == slot - 1 ? det_form : w) }.join(" ")
        sentence = [ ex.sentence_before, shown, ex.sentence_after ].join(" ").gsub(/\s+([.,!?;:])/, '\1').squeeze(" ").strip
        form = stem + end_form
        { "sentence" => sentence, "form" => form, "ending" => end_form, "decl" => line_decl, "det" => det_form,
          "options" => shared, "full" => sentence.sub("___", form) }
      end
      lines = [ line.call(det["form"], ending, decl), line.call(other_det, other_ending, twin) ]
      lines.reverse! if Zlib.crc32(ex.public_id) .odd? # which comes first is not a cue
      { "format" => "pair", "drill_kind" => "adj", "lemma" => key, "word" => tokens[slot]["lemma"], "case" => kase, "gn" => gn,
        "lines" => lines, "result" => nil, "answer" => nil, "new" => false }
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
