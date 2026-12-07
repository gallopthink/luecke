module Learning
  # WHY an answer was wrong: one cause per wrong word, read from the whole phrase the learner typed (owner, 2026-12-07: "build a matrix
  # where all reasonable wrong answers are connected to a likely cause"). Pure: needs only the Grammar::Inflector.
  #
  # The idea: the learner's answer is itself a phrase in SOME case, gender and number. "der Patient" for "des Patienten" reads as
  # Nominativ maskulin (der + Patient both fit), so the gender was right and the CASE was missed. "den Rathaus" for "das Rathaus" reads
  # as Akkusativ maskulin: the case was right, the GENDER was missed. Every reading of the answer is scored by how many of its words fit
  # it; the best reading is compared with the expected one. A word that fits the best reading carries the phrase's cause; a word that
  # fits no reading gets a cause of its own (an ending dropped, a declension mix-up, a plural formed wrongly, a typo).
  #
  # THE MATRIX (cause, where, example typed → expected, which memory it feeds):
  #
  #   article / pronoun / adjective agreeing with the phrase
  #     :case            other case, right gender+number   der Patient → des Patienten,  dem → den       case of the verb / preposition
  #     :gender          right case, other gender          den Rathaus → das Rathaus                     gender of the noun
  #     :number          right case, plural ↔ singular     die Kind → das Kind (die = pl)                plural of the noun
  #     :case_and_gender both differ, no simpler reading   einen Zeit → einer Zeit (nach)                 case (gender stays unproven)
  #     :ambiguous       two simplest readings tie         der Frau → die Frau (Akk): Dat f or Nom m      nothing
  #   article
  #     :ending_dropped  expected article minus its end    mein → meinen, diese → dieser, ein → eine      nothing (gender only if the
  #                                                                                                       noun's gender is shaky, below)
  #     :article_type    another article word              ein → der, kein → ein                         nothing
  #   adjective
  #     :follows_article right ending for the learner's    ein interessanten → ein interessantes:        same as the article's cause
  #                      own (wrong) article                the adjective agrees with what was typed
  #     :declension      right case+gender, ending of      des schönes Wetters → schönen                 adjective endings
  #                      another declension (strong/weak)   technischen Probleme → technischer (no art.)
  #     :adj_ending      any other adjective ending        neuer → neuen (Akk m)                          adjective endings
  #   noun
  #     :dat_pl_n        Dativ plural without -n           mit Haare → Haaren                             noun endings (not plural)
  #     :gen_s           Genitiv without -(e)s             des Wetter → Wetters                           noun endings
  #     :n_decl          n-Deklination ending missing      den Assistent → Assistenten                    n-Deklination
  #                      or added where none belongs        der Kollegen → Kollege (Nom)
  #     :ending_added    an ending the noun does not take, einer Minuten → Minute (feminine: no     noun endings (not plural)
  #                      with the rest of the phrase        ending in the singular), des Tischen → Tisch
  #                      singular
  #     :plural_form     plural built wrongly              die Cheffen → Chefs, Wahlen ok, Mütters        plural of the noun
  #     :number          singular for plural or back       die Chef → die Chefs                           plural of the noun
  #   any word
  #     :typo            not a German form, 1–2 letters    neugirifes → neugieriger                       nothing
  #                      off the expected word
  #     :wrong_word      another real word                 —                                              nothing
  #     :word_count      words missing or added            (whole answer)                                 nothing
  #
  # Result: { causes: [{slot:, role:, given:, expected:, cause:, alternatives: [...]}], reading: {case:, gn:} or nil, clear: bool }
  module ErrorCause
    CASES = %w[nom akk dat gen].freeze
    GNS = %w[m f n pl].freeze
    DET_DECL = { "def" => "weak", "dem" => "weak", "indef" => "mixed", "neg" => "mixed", "poss" => "mixed" }.freeze

    module_function

    def call(token_info:, raw_answer:, inflector:)
      info = Array(token_info).map { |t| t.to_h.transform_keys(&:to_s) }
      expected = info.map { |t| t["form"].to_s }
      given = raw_answer.to_s.strip.split(/\s+/)
      if given.size != expected.size
        return { causes: [ { slot: nil, role: nil, given: raw_answer.to_s, expected: expected.join(" "), cause: :word_count, alternatives: [] } ],
                 reading: nil, clear: true }
      end

      want = expected_reading(info)
      readings = given.each_with_index.map { |g, i| readings_for(g, info[i], inflector, given, info) }
      # an expected form that is the same for several genders / persons ("ihm": er AND es) is right for each of them
      if want
        alts = info.each_with_index.flat_map do |t, i|
          next [] unless %w[det pron].include?(t["role"].to_s)

          loose = t["role"].to_s == "pron" ? t.merge("lemma" => nil) : t # "ihm" is er's AND es's Dativ
          readings_for(t["form"].to_s, loose, inflector, expected, info)
        end.select { |c, _| c == want[:case] }
        want = want.merge(alts: alts.map { |c, g| { case: c, gn: g } })
      end
      best, tie = best_reading(readings, want)
      causes = []
      given.each_with_index do |g, i|
        next if fold(g) == fold(expected[i])

        causes << slot_cause(i, g, info[i], expected[i], readings[i], best, tie, want, inflector, given, info)
      end
      { causes: causes, reading: best, clear: causes.none? { |c| c[:cause] == :ambiguous } }
    end

    # What one cause means for the word memory: { gender: true/false/nil (nil = no signal or unsure), case: ..., plural:, ndecl:, adj:,
    # noun_ending: }. A clear :gender is a gender miss; :ending_dropped / :ambiguous only say "maybe gender" (:maybe_gender).
    def memory(result)
      kinds = result[:causes].map { |c| c[:cause] }
      {
        gender: kinds.include?(:gender) ? true : nil,
        maybe_gender: kinds.include?(:ending_dropped) || result[:causes].any? { |c| c[:cause] == :ambiguous && c[:alternatives].include?(:gender) },
        case: (kinds & %i[case case_and_gender]).any?,
        plural: (kinds & %i[plural_form number]).any?,
        ndecl: kinds.include?(:n_decl),
        adj: (kinds & %i[declension adj_ending]).any?,
        noun: (kinds & %i[n_decl plural_form number dat_pl_n gen_s ending_added]).any?
      }
    end

    # ---- readings ------------------------------------------------------------------------------------------------------------

    def expected_reading(info)
      facets = info.flat_map { |t| Array(t["facets"]) }
      f = facets.find { |x| x["case"] && x["gn"] }
      return { case: f["case"], gn: f["gn"] } if f

      p = facets.find { |x| x["case"] && x["person"] } # personal / reflexive pronoun: the person stands where the gender would
      return { case: p["case"], gn: "p:#{p['person']}" } if p

      c = facets.find { |x| x["case"] } # jemand, man, wer: only a case
      c ? { case: c["case"], gn: "-" } : nil
    end

    # Every (case, gn) the typed word can stand in, as a Set of [case, gn]. For an adjective, only readings in the declension the
    # learner's own article asks for count; readings in another declension are kept apart (:other_decl).
    def readings_for(word, t, inflector, given, info)
      role = t["role"].to_s
      case role
      when "det", "pron"
        list = t["lemma"] ? inflector.analyze(word, hint_lemma: t["lemma"]) : []
        list = inflector.analyze(word).select { |a| a.role.to_s == role } if list.empty? && role == "pron"
        list.flat_map(&:facets).filter_map do |f|
          if f["case"] && f["gn"] then [ f["case"], f["gn"] ]
          elsif f["case"] && f["person"] then [ f["case"], "p:#{f['person']}" ]
          elsif f["case"] then [ f["case"], "-" ]
          end
        end.uniq
      when "adj"
        decl = adj_decl_for(given, info, inflector)
        all = inflector.analyze(word, hint_lemma: t["lemma"]).flat_map(&:facets).select { |f| f["case"] && f["gn"] }
        own = all.select { |f| decl.nil? || f["decl"] == decl }.map { |f| [ f["case"], f["gn"] ] }.uniq
        own.empty? ? [] : own
      when "noun"
        noun_readings(word, t, inflector)
      else
        []
      end
    end

    # The declension the adjective follows, from the article the learner TYPED (strong when there is none).
    def adj_decl_for(given, info, inflector)
      i = info.index { |t| t["role"] == "det" } or return "strong"
      f = inflector.analyze(given[i], hint_lemma: info[i]["lemma"]).flat_map(&:facets).find { |x| x["det_type"] }
      f ||= inflector.analyze(given[i]).flat_map(&:facets).find { |x| x["det_type"] }
      f ? DET_DECL[f["det_type"]] : nil
    end

    # Noun forms by case and number: the noun says nothing about gender, so it fits every gender of a matching number.
    def noun_readings(word, t, inflector)
      noun = inflector.lexicon.noun(t["lemma"]) or return []
      out = []
      CASES.each do |k|
        %w[sg pl].each do |num|
          forms = (inflector.noun_forms(noun, k, num).first rescue [])
          next unless forms.any? { |f| fold(f) == fold(word) }

          (num == "pl" ? [ "pl" ] : %w[m f n]).each { |gn| out << [ k, gn ] }
        end
      end
      out.uniq
    end

    # The reading most words fit; among equals, the one closest to the expected (fewest of case / gender / number changed). tie = the
    # simplest readings differ in WHAT changed (case vs gender), so the cause cannot be told.
    def best_reading(readings, want)
      candidates = readings.flatten(1).uniq
      return [ nil, false ] if candidates.empty? || want.nil?

      scored = candidates.map { |r| [ r, readings.count { |rs| rs.include?(r) }, distance(r, want) ] }
      top = scored.map { |_, n, _| n }.max
      pool = scored.select { |_, n, _| n == top }
      low = pool.map { |_, _, d| d.size }.min
      simplest = pool.select { |_, _, d| d.size == low }
      kinds = simplest.map { |_, _, d| d }.uniq
      [ { case: simplest.first[0][0], gn: simplest.first[0][1] }, kinds.size > 1 ]
    end

    def distance(r, want)
      options = [ want ] + Array(want[:alts])
      options.map { |w| distance1(r, w) }.min_by(&:size)
    end

    def distance1(r, want)
      d = []
      d << :case if r[0] != want[:case]
      if r[1] != want[:gn]
        third = ->(x) { x.to_s.match?(/\Ap:3sg_[mfn]\z/) }
        d << if third.(r[1]) && third.(want[:gn]) then :gender # ihn for es: the gender of what the pronoun stands for
        elsif r[1].to_s.start_with?("p:") || want[:gn].to_s.start_with?("p:") then :person
        elsif (r[1] == "pl") ^ (want[:gn] == "pl") then :number
        else :gender
        end
      end
      d
    end

    # ---- one wrong word ----------------------------------------------------------------------------------------------------------

    def slot_cause(i, g, t, exp, rs, best, tie, want, inflector, given, info)
      role = t["role"].to_s
      base = { slot: i, role: role, given: g, expected: exp, alternatives: [] }
      if role == "noun"
        # "einer Minuten" for "einer Minute": the article stays singular, so the -n is an ending added to the noun (taken for a Genitiv /
        # Dativ ending), not a plural (owner, 2026-12-07: "I thought this was the genitive ending, not plural")
        others_sg = given.each_index.any? { |j| j != i && %w[det adj].include?(info[j]["role"].to_s) } &&
                    given.each_index.reject { |j| j == i || !%w[det adj].include?(info[j]["role"].to_s) }.all? { |j| readings_for(given[j], info[j], inflector, given, info).none? { |_, gn| gn == "pl" } }
        gf, ef = fold(g), fold(exp)
        reading = [ best && best[:case], best && best[:gn] ]
        others_wrong = given.each_index.any? { |j| j != i && %w[det adj].include?(info[j]["role"].to_s) && fold(given[j]) != fold(info[j]["form"].to_s) }
        if others_wrong && best && rs.include?(reading) && (d = distance(reading, want)).any? && !tie
          # the noun agrees with the phrase the learner built ("jedes Falls" for "jeden Fall"): one mistake, the phrase's
          return base.merge(cause: cause_from(d), alternatives: d)
        end
        return base.merge(cause: :ending_added) if others_sg && (gf == "#{ef}n" || gf == "#{ef}en" || gf == "#{ef}s" || gf == "#{ef}es")

        return base.merge(cause: noun_cause(g, t, exp, inflector))
      end

      if %w[det pron].include?(role) && fold(exp).start_with?(fold(g)) && fold(exp).length > fold(g).length
        return base.merge(cause: :ending_dropped)
      end

      if rs.empty?
        if role == "adj"
          all = inflector.analyze(g, hint_lemma: t["lemma"]).flat_map(&:facets)
          want_f = Array(t["facets"]).first || {}
          # an ending of another declension: "des rotes Autos" (strong after a der-word), "technischen Probleme" (weak without article)
          return base.merge(cause: :declension) if all.any? { |f| f["decl"] }
        end
        return base.merge(cause: other_word(g, t, exp, inflector))
      end

      reading = [ best && best[:case], best && best[:gn] ]
      unless rs.include?(reading)
        # the word itself fits none of the phrase's best reading: judge it alone against the expected
        own = rs.map { |r| distance(r, want) }.min_by(&:size) || []
        if role == "adj"
          # "mein ehrliche Nachbar": -e is the ending of "der ehrliche Nachbar", right case and gender in another declension
          all = inflector.analyze(g, hint_lemma: t["lemma"]).flat_map(&:facets)
          return base.merge(cause: :declension, alternatives: own) if all.any? { |f| f["case"] == want[:case] && f["gn"] == want[:gn] }

          return base.merge(cause: :adj_ending, alternatives: own)
        end
        return base.merge(cause: cause_from(own), alternatives: own)
      end
      d = distance(reading, want)
      if role == "adj" && d.empty?
        return base.merge(cause: :declension)
      end
      if role == "adj" && info.any? { |x| x["role"] == "det" }
        det_i = info.index { |x| x["role"] == "det" }
        return base.merge(cause: :follows_article, alternatives: d) if fold(given[det_i]) != fold(info[det_i]["form"].to_s)
      end
      return base.merge(cause: :ambiguous, alternatives: ambiguous_kinds(rs, want)) if tie

      base.merge(cause: cause_from(d), alternatives: d)
    end

    def ambiguous_kinds(rs, want)
      ds = rs.map { |r| distance(r, want) }
      low = ds.map(&:size).min
      ds.select { |d| d.size == low }.flatten.uniq
    end

    def cause_from(d)
      return :ending_dropped if d.empty?
      return d.first if d.size == 1
      return :case_and_gender if d.include?(:case)

      :ambiguous
    end

    def noun_cause(g, t, exp, inflector)
      gf, ef = fold(g), fold(exp)
      facets = Array(t["facets"])
      phen = facets.map { |f| f["phenomenon"] }
      return :dat_pl_n if phen.include?("dat_pl_n") && ef == "#{gf}n"
      return :gen_s if phen.include?("gen_sg_s") && (ef == "#{gf}s" || ef == "#{gf}es")
      noun = inflector.lexicon.noun(t["lemma"])
      if noun&.n_decl
        lemma = fold(noun.lemma)
        return :n_decl if (gf == lemma && ef != lemma) || (ef == lemma && gf.start_with?(lemma) && gf != lemma)
      end
      if noun
        sg = CASES.flat_map { |k| (inflector.noun_forms(noun, k, "sg").first rescue []) }.map { |f| fold(f) }
        pl = CASES.flat_map { |k| (inflector.noun_forms(noun, k, "pl").first rescue []) }.map { |f| fold(f) }
        return :number if (phen.include?("plural_formation") && sg.include?(gf)) || (!phen.include?("plural_formation") && pl.include?(gf))
        return :plural_form if phen.include?("plural_formation") && gf.start_with?(fold(noun.lemma)[0, 3])
      end
      return :plural_form if phen.include?("plural_formation") && close?(gf, ef, 3)

      close?(gf, ef, 2) ? :typo : :wrong_word
    end

    def other_word(g, t, exp, inflector)
      return :article_type if t["role"].to_s == "det" && inflector.analyze(g).any? { |a| a.role.to_s == "det" }
      return :typo if !inflector.known_form?(g) && close?(fold(g), fold(exp), 2)

      :wrong_word
    end

    def close?(a, b, max)
      return false if (a.length - b.length).abs > max

      prev = (0..b.length).to_a
      a.each_char.with_index(1) do |ca, i|
        cur = [ i ]
        b.each_char.with_index(1) { |cb, j| cur << [ prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (ca == cb ? 0 : 1) ].min }
        prev = cur
      end
      prev.last <= max
    end

    def fold(s) = s.to_s.downcase.unicode_normalize(:nfc)
  end
end
