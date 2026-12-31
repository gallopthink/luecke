module Content
  # One short German explanation per wrong word: what the learner wrote (form, case/gender/number it really is), what this position needs and why,
  # and the ending rule. Data driven: readings come from the inflector's reverse index (Grammar::KnownForms) and the paradigms, the needs from the
  # item's token_info, gap and trigger. Pure and deterministic; every word has a mandatory safe fallback and nothing here raises.
  #
  #   Content::WordExplainer.call(exercise:, errors: diagnosis[:errors], learner_level: "A2") -> [Explanation]
  class WordExplainer
    # table: optional case x gender grid of the endings / forms with the learner's cell(s) and the right cell marked (see #table_for).
    Explanation = Struct.new(:slot, :given, :expected, :text, :source, :table, keyword_init: true) do
      def to_h = { slot: slot, given: given, expected: expected, text: text }.tap { |h| h[:table] = table if table }
      def fallback? = source == :fallback
    end

    CASES = Grammar::Data::CASES
    GNS = Grammar::Data::GNS
    NOUN_NUMBERS = %w[sg pl].freeze

    def self.call(**kw) = new(**kw).call

    # DO NOT REMOVE (owner requirement, 2026-12-09): the adjective declension grid outside a sentence, for the drill's adjective cards.
    def self.adj_grid(decl:, kase:, gn:, given: nil)
      new(exercise: nil, errors: []).send(:adj_table, { role: "adj", given: given.to_s }, { "decl" => decl, "case" => kase, "gn" => gn })
    end

    # The determiner grid of a quiz phrase card ("den neuen Schrank"): the forms of that article for every case and gender, the right one
    # marked and the learner's article red (owner, 2026-12-13: "show the table for both the determiner and the adjective").
    def self.det_grid(det_type:, lemma:, kase:, gn:, given: nil)
      new(exercise: nil, errors: []).send(:det_table, { role: "det", given: given.to_s }, { "lemma" => lemma }, { "det_type" => det_type, "case" => kase, "gn" => gn })
    end

    def initialize(exercise:, errors:, learner_level: "A2", registry: Grammar::Registry.current)
      @exercise = exercise
      @errors = Array(errors)
      @simple = learner_level.to_s == "A1"
      @registry = registry
      @inflector = registry.inflector
      @paradigms = registry.inflector.paradigms
      @lexicon = registry.inflector.lexicon
      @gap = exercise&.gap.to_h.transform_keys(&:to_s)
    end

    def call
      @errors.sort_by { |e| e[:slot] }.map { |err| explain(err) }
    end

    private

    def say(key, **vals) = I18n.t("explain.#{key}", **vals)

    def explain(err)
      info = Array(@exercise.token_info)[err[:slot]].to_h.transform_keys(&:to_s)
      text = case err[:role].to_s
      when "det" then det_text(err, info)
      when "adj" then adj_text(err, info)
      when "noun" then noun_text(err, info)
      when "pron" then pron_text(err, info)
      when "verb" then verb_text(err, info)
      end
      return fallback(err, info) if text.blank? || text.include?("%{")

      Explanation.new(slot: err[:slot], given: err[:given], expected: err[:expected], text: text, source: :computed, table: table_for(err, info))
    rescue StandardError => e
      Rails.logger.warn("word explanation fell back: #{e.class}: #{e.message}") if defined?(Rails)
      fallback(err, (Array(@exercise.token_info)[err[:slot]].to_h.transform_keys(&:to_s) rescue {}))
    end

    # The grid is still shown when no sentence could be written: the learner can see the forms and find the right cell.
    def fallback(err, info = {})
      Explanation.new(slot: err[:slot], given: err[:given], expected: err[:expected], source: :fallback,
                      text: article_reason(err) || wrong_prep_reason(err) || say("fallback", given: err[:given], expected: err[:expected]), table: table_for(err, info))
    end

    # A wrong preposition: what the learner's preposition is for, so the mix-up is explained (owner, 2026-12-20: "for such a clear
    # preposition mix-up, remind the user what the mistaken preposition is for").
    PREP_USE = {
      "in" => "„in“: drinnen (wo?) oder hinein (wohin?): im Kino, ins Kino.", "an" => "„an“: direkt am Rand oder daneben: am Fenster, an die Wand.",
      "auf" => "„auf“: oben auf einer Fläche: auf dem Tisch, auf den Balkon.", "zu" => "„zu“: Ziel, eine Person oder ein Ort, wo man etwas macht, ohne hinein: zum Arzt, zur Haltestelle.",
      "nach" => "„nach“: Städte und Länder ohne Artikel, nach Hause, und zeitlich danach: nach Berlin, nach dem Essen.",
      "bei" => "„bei“: bei einer Person, in ihrem Laden oder ihrer Praxis: beim Arzt, bei Oma.", "aus" => "„aus“: von drinnen heraus: aus dem Haus, aus Spanien.",
      "von" => "„von“: woher etwas kommt oder wem es gehört: ein Brief von meiner Mutter, ich komme von der Arbeit, ein Freund von mir. Nicht für Angst oder Schutz: dafür „vor“.", "mit" => "„mit“: zusammen mit, oder ein Mittel: mit dir, mit dem Bus.",
      "für" => "„für“: für jemanden, ein Zweck oder eine geplante Dauer: für dich, für zwei Wochen.", "über" => "„über“: oben drüber, quer hinüber oder ein Thema: über dem Tisch, über die Straße.",
      "unter" => "„unter“: darunter: unter dem Tisch.", "vor" => "„vor“: davor (Ort: vor dem Haus), schon vorbei (Zeit: vor einer Woche), oder das, wovor man Angst hat oder sich schützt (Angst vor dem Hund, sich verstecken vor jemandem, sicher vor Gefahr). Immer Dativ, wenn es nicht um eine Richtung geht.",
      "hinter" => "„hinter“: dahinter: hinter dem Haus.", "neben" => "„neben“: direkt daneben: neben der Tür.", "zwischen" => "„zwischen“: in der Mitte von zwei Dingen: zwischen den Stühlen.",
      "um" => "„um“: Uhrzeit oder rund herum: um acht Uhr, um den Tisch.", "seit" => "„seit“: begann in der Vergangenheit und dauert noch: seit einem Jahr.",
      "durch" => "„durch“: auf einer Seite hinein, auf der anderen hinaus: durch den Park.", "gegen" => "„gegen“: dagegen, oder ungefähr (Zeit): gegen die Wand, gegen acht.",
      "ohne" => "„ohne“: nicht mit: ohne Zucker.", "wegen" => "„wegen“: der Grund: wegen des Regens.", "trotz" => "„trotz“: obwohl etwas dagegen spricht: trotz des Regens.",
      "während" => "„während“: in der gleichen Zeit: während des Essens.", "ab" => "„ab“: von einem Zeitpunkt an: ab Montag.", "bis" => "„bis“: das Ende: bis Montag."
    }.freeze
    PREP_LONG = { "im" => "in", "ins" => "in", "am" => "an", "ans" => "an", "aufs" => "auf", "zum" => "zu", "zur" => "zu", "beim" => "bei", "vom" => "von" }.freeze

    def wrong_prep_reason(err)
      given, expected = [ err[:given], err[:expected] ].map { |w| w.to_s.downcase }.map { |w| PREP_LONG.fetch(w, w) }
      return nil unless given != expected && PREP_USE.key?(given) && PREP_USE.key?(expected)

      [ say("fallback", given: err[:given], expected: err[:expected]), "Wofür „#{err[:given]}“ ist: #{PREP_USE[given]}", "Hier: #{PREP_USE[expected]}" ].join(" ")
    end

    # A fixed article in a preposition gap ("durch ein Wunder") has no grammar facets, so the usual text cannot be written; the noun's
    # gender and the gap's case still say why (owner, 2026-12-20: "„einen“ stimmt hier nicht. Richtig: „ein“." -> "amazing").
    ARTICLE_FORM = /\A(d(er|ie|as|en|em|es)|k?ein(e|en|em|er|es)?|(m|d|s)ein(e|en|em|er|es)?|ihr(e|en|em|er|es)?|unser(e|en|em|er|es)?|eu(e)?r(e|en|em|er|es)?)\z/i

    SG_END = { "m" => { "nom" => "", "akk" => "en", "dat" => "em", "gen" => "es" }, "n" => { "nom" => "", "akk" => "", "dat" => "em", "gen" => "es" },
               "f" => { "nom" => "e", "akk" => "e", "dat" => "er", "gen" => "er" } }.freeze
    PL_END = { "nom" => "e", "akk" => "e", "dat" => "en", "gen" => "er" }.freeze

    # an ein-word or possessive ("ihre", "meinen") whose ending fits the plural of this case and not the gender's singular
    def plural_article?(form, gender, kase)
      stem = form.to_s.downcase[/\A(k?ein|mein|dein|sein|ihr|unser|eu(e)?r)/] or return false
      ending = form.to_s.downcase.delete_prefix(stem)
      ending == PL_END[kase] && ending != SG_END.dig(gender, kase)
    end

    def article_reason(err)
      given, expected = err[:given].to_s, err[:expected].to_s
      return nil unless given.match?(ARTICLE_FORM) && expected.match?(ARTICLE_FORM)

      words = Array(@exercise.answers).first.to_s.split
      noun = words.drop(err[:slot].to_i + 1).find { |w| w.match?(/\A[[:upper:]]/) } or return nil
      lex = Grammar::Registry.current.lexicon
      entry = lex.noun(noun) || lex.noun(noun.sub(/(e?s|e?n)\z/, "")) or return nil
      kase = @exercise.gap.is_a?(Hash) ? @exercise.gap["case"].presence : nil
      gender = { "m" => "maskulin", "f" => "feminin", "n" => "neutral" }[entry.gender] or return nil
      art = { "m" => "der", "f" => "die", "n" => "das" }[entry.gender]
      # plural when the expected article does not fit the noun's gender in the singular ("ihre Enkel": Enkel is masculine, so "ihre"
      # can only be plural; owner, 2026-12-20: "-en is the masculine Akk ending, but this was somehow still wrong")
      plural = kase && plural_article?(expected, entry.gender, kase)
      parts = plural ? [ "„#{noun}“ ist hier Plural (die #{entry.plural.presence || noun})." ] : [ "„#{entry.lemma}“ ist #{gender} (#{art} #{entry.lemma})." ]
      parts << "#{case_de(kase)}#{" Plural" if plural}: „#{expected}“, nicht „#{given}“." if kase
      parts << "„#{given}“ wäre #{entry.gender == "m" ? "maskulin Singular" : "Singular"}." if plural && given.downcase.end_with?("en") && kase == "akk"
      parts << "„#{given}“ steht nur bei maskulinen Nomen im Akkusativ." if !plural && given.downcase.end_with?("einen") && entry.gender != "m"
      parts.join(" ")
    end

    # --- labels --------------------------------------------------------------------------------------------------------
    def case_de(kase) = I18n.t("grammar_terms.case.#{kase}")

    def gn_de(gn) = gn == "pl" ? I18n.t("grammar_terms.number.pl") : I18n.t("grammar_terms.gender.#{gn}")

    def pos_label(kase, gn) = [ case_de(kase), (gn_de(gn) if gn) ].compact.join(" ")

    def facet(info) = Array(info["facets"]).first.to_h.transform_keys(&:to_s)

    def fold(str) = Content::TextNormalizer.fold(str.to_s)

    # [{case:, gn:}] -> "Nominativ/Akkusativ feminin/Plural, Dativ ..." (cases with the same genders are merged; at most `limit` pieces).
    def cells_text(cells, limit: 3)
      by_case = cells.uniq.group_by { |c| c[:case] }.transform_values { |v| v.map { |c| c[:gn] }.uniq }
      by_gns = by_case.group_by { |_kase, gns| GNS.select { |g| gns.include?(g) } }
      pieces = by_gns.map do |gns, rows|
        cases = rows.map(&:first).sort_by { |c| CASES.index(c) }.map { |c| case_de(c) }.join("/")
        gns.size == GNS.size || gns.empty? ? cases : "#{cases} #{gns.map { |g| gn_de(g) }.join("/")}"
      end
      pieces.size > limit ? "#{pieces.first(limit).join(', ')} usw." : pieces.to_sentence(two_words_connector: " oder ", last_word_connector: " oder ")
    end

    # Fewest differing features first; the gender/number of the gap is known, so "same gender, other case" is the likelier slip.
    def distance(cell, want) = [ (cell[:case] != want[:case] ? 1 : 0) + (cell[:gn] != want[:gn] ? 1 : 0), cell[:gn] == want[:gn] ? 0 : 1 ]

    def best_cell(cells, want) = cells.min_by { |c| distance(c, want) }

    def reading_sentence(given, cells, want)
      best = best_cell(cells, want)
      others = cells.uniq - [ best ]
      reading = pos_label(best[:case], best[:gn])
      return say("reading", given: given, reading: reading) if others.empty? || @simple

      say("reading_alt", given: given, reading: reading, alt: cells_text(others))
    end

    # --- why this case ---------------------------------------------------------------------------------------------------
    def reason_sentence(kase)
      kind, id = @exercise.trigger_key.to_s.split(":", 2)
      c = case_de(kase)
      if kind == "construction" && id == "subjekt" && kase == "nom"
        say("reason_subjekt", case: c)
      elsif kind == "construction" && id == "sein_praedikat" && kase == "nom"
        say("reason_sein")
      elsif kind == "verb" && (verb = @lexicon.verb(id))
        say(single_object_case?(verb) ? "reason_verb_always" : "reason_verb", word: verb.lemma, case: c, asks: asks)
      elsif kind == "prep" && (prep = @lexicon.prep(id))
        prep_reason(prep, kase, c)
      else
        say("reason_generic", case: c)
      end
    end

    # A1 learners know "braucht", not "verlangt".
    def asks = @simple ? "braucht" : "verlangt"

    # "„mit“ verlangt immer den Dativ." / "„vor“ ist eine Wechselpräposition: Wo? (Ort) = Dativ, Wohin? (Richtung) = Akkusativ. Hier: Wo? Dativ."
    def prep_reason(prep, kase, case_name)
      governs = Array(prep.governs)
      if governs.size > 1 && (governs - %w[akk dat]).empty?
        return say("reason_wechsel", word: prep.lemma, question: (kase == "dat" ? "Wo?" : "Wohin?"), case: case_name)
      end

      say(governs.size == 1 ? "reason_prep_always" : "reason_prep", word: prep.lemma, case: case_name, asks: asks)
    end

    # true when the verb has exactly one object case (nominative subject aside): then "immer" is right ("„helfen“ verlangt immer den Dativ").
    def single_object_case?(verb) = Array(verb.governs).map { |g| g.to_h.transform_keys(&:to_s)["case"] }.reject { |c| c == "nom" }.uniq.size == 1

    def gender_sentence(want_gn)
      noun = @exercise.head_lemma.to_s
      return nil if noun.empty?

      want_gn == "pl" ? say("plural_here", noun: noun) : say("gender", noun: noun, gn: gn_de(want_gn))
    end

    def need_form(pos, expected, bare)
      say(bare ? "need_form_bare" : "need_form", pos: pos, expected: expected)
    end

    # --- the grid ---------------------------------------------------------------------------------------------------------
    # DO NOT REMOVE (owner requirement, repeated 2026-12-01 and 2026-12-09): these grids are the learner's main tool to check a declension
    # after a mistake, in the sentence feedback (answers/_feedback) and under the drill's adjective cards. Never drop them in a refactor.
    # Case (rows) x gender/plural (columns) with the endings of the adjective declension or the forms of the determiner. The cell(s) the learner's
    # word belongs to are marked "given" (a form like -e fits several cells), the right one "expected". nil for other word classes.
    TABLE_GNS = %w[m n f pl].freeze # the order learners know: der/das/die/die

    def table_for(err, info)
      ef = facet(info)
      case err[:role].to_s
      when "adj" then adj_table(err, ef)
      when "det" then det_table(err, info, ef)
      when "pron" then pron_table(err, info, ef)
      end
    rescue StandardError
      nil
    end

    def adj_table(err, ef)
      decl = ef["decl"] or return nil
      given = adj_given_ending(err) || typed_ending(err[:given])
      cell = ->(kase, gn) { (e = @paradigms.adj_ending(decl, kase, gn)) && "-#{e}" }
      table = grid(say("ctx_#{decl}"), cell, ef, given.present? ? "-#{given}" : nil)
      # no ending at all ("das neu Gesetz"): no cell has it, so it is named under the grid instead of leaving the grid without red
      table["unmatched"] ||= err[:given].to_s if given.blank? && err[:given].present?
      table
    end

    def det_table(err, info, ef)
      type = ef["det_type"] or return nil
      cell = lambda do |kase, gn|
        forms = case type
        when "def", "indef", "neg" then @paradigms.article_forms(type, kase, gn)
        when "poss" then @paradigms.possessive_forms(info["lemma"], kase, gn)
        when "dem" then @paradigms.demonstrative_forms(info["lemma"], kase, gn)
        end
        forms&.first
      end
      grid(I18n.t("notes.det_type.#{type}").upcase_first, cell, ef, err[:given], fold_match: true)
    end

    # Possessive ("deinen" for "deinem"), demonstrative and relative pronouns: the same grid as for the determiner. Personal and reflexive
    # pronouns depend on the person, not on gender: their grid has the persons (ich, du, er ...) as columns.
    def pron_table(err, info, ef)
      type = ef["pron_type"]
      return person_table(err, ef) if %w[personal reflexive].include?(type) && ef["person"]

      lemma = info["lemma"]
      cell = lambda do |kase, gn|
        case type
        when "possessive" then @paradigms.pronoun("possessive", lemma, kase, gn).first
        when "demonstrative" then @paradigms.pronoun("demonstrative", gn, kase).first
        when "relative" then @paradigms.pronoun("relative", gn, kase).first
        when "indefinite" then @paradigms.pronoun("indefinite", lemma, kase, gn).first
        end
      end
      return nil unless %w[possessive demonstrative relative].include?(type) || (type == "indefinite" && ef["gn"])

      caption = { "possessive" => "Possessivpronomen", "demonstrative" => "Demonstrativpronomen", "relative" => "Relativpronomen",
                  "indefinite" => "Indefinitpronomen" }.fetch(type)
      grid(caption, cell, ef, err[:given], fold_match: true)
    end

    PERSON_KEYS = %w[1sg 2sg 3sg_m 3sg_f 3sg_n 1pl 2pl 3pl formal].freeze

    # Case x person grid of the personal (or reflexive) pronouns: the right cell is marked, and EVERY cell the learner's word could be (we do
    # not know which one they meant: "ihr" is the Nominativ of "ihr" and the Dativ of "sie").
    def person_table(err, ef)
      type = ef["pron_type"]
      cell = ->(kase, person) { @paradigms.pronoun(type, person, kase).first }
      kases = CASES.select { |k| PERSON_KEYS.any? { |p| cell.call(k, p) } }
      given = err[:given]
      fits = kases.product(PERSON_KEYS).select do |k, p|
        text = cell.call(k, p)
        !(k == ef["case"] && p == ef["person"]) && given && text && fold(text) == fold(given)
      end
      marked = fits
      headers = PERSON_KEYS.map { |p| p == "3pl" ? "#{nominative(p)} (Pl.)" : nominative(p) }
      rows = kases.map do |kase|
        cells = PERSON_KEYS.map do |person|
          state = if kase == ef["case"] && person == ef["person"] then "expected"
          elsif marked.include?([ kase, person ]) then "given"
          end
          { "text" => cell.call(kase, person) || "–", "state" => state }
        end
        { "label" => case_de(kase), "cells" => cells }
      end
      { "caption" => (type == "reflexive" ? "Reflexivpronomen" : "Personalpronomen"), "headers" => headers, "rows" => rows }
    end

    def grid(caption, cell, ef, given, fold_match: false)
      same = ->(text) { given && text && (fold_match ? fold(text) == fold(given) : text == given) }
      # EVERY cell the learner's form fits is red, in all columns: the table shows where that form belongs, not a guess at what they meant
      marked = CASES.product(TABLE_GNS).select { |kase, gn| !(kase == ef["case"] && gn == ef["gn"]) && same.call(cell.call(kase, gn)) }
      rows = CASES.map do |kase|
        cells = TABLE_GNS.map do |gn|
          text = cell.call(kase, gn)
          state = if kase == ef["case"] && gn == ef["gn"] then "expected"
          elsif marked.include?([ kase, gn ]) then "given"
          end
          { "text" => text || "–", "state" => state }
        end
        { "label" => case_de(kase), "cells" => cells }
      end
      # the learner's word is in no cell of this table (a strong -es after "des"): say so, in red, instead of showing nothing
      { "caption" => caption, "headers" => TABLE_GNS.map { |gn| gn_de(gn) }, "rows" => rows, "unmatched" => (given.to_s if marked.empty? && given.present?) }.compact
    end

    # --- articles and possessive/demonstrative determiners ------------------------------------------------------------
    def det_text(err, info)
      ef = facet(info)
      want = { case: ef["case"], gn: ef["gn"] }
      pos = pos_label(want[:case], want[:gn])
      bare = %w[indef neg poss].include?(ef["det_type"]) && fold(err[:expected]) == fold(info["lemma"])
      cells = err[:given_analyses].to_a.select { |a| a.lemma == info["lemma"] }.flat_map(&:facets).select { |f| f["word_class"] == "art" }
                                  .map { |f| { case: f["case"], gn: f["gn"] } }.uniq
      return [ say("not_form_of", given: err[:given], lemma: info["lemma"]), need_form(pos, err[:expected], bare) ].join(" ") if err[:given_analyses].to_a.empty?
      return other_word_text(err, info, ef, pos, bare) if cells.empty?

      best = best_cell(cells, want)
      return nil if best == want

      parts = [ reading_sentence(err[:given], cells, want) ]
      parts << reason_sentence(want[:case]) if best[:case] != want[:case]
      parts << gender_sentence(want[:gn]) if best[:gn] != want[:gn]
      parts << need_form(pos, err[:expected], bare)
      parts.compact.join(" ")
    end

    def other_word_text(err, info, ef, pos, bare)
      return [ say("other_word_simple", given: err[:given]), say("need_word", lemma: info["lemma"], what: ""), need_form(pos, err[:expected], bare) ].join(" ") if @simple

      kinds = err[:given_analyses].flat_map(&:facets).filter_map { |f| f["det_type"] }.uniq
      what = kinds.any? ? " (#{I18n.t("notes.det_type.#{kinds.first}")})" : ""
      need_kind = ef["det_type"] ? " (#{I18n.t("notes.det_type.#{ef['det_type']}")})" : ""
      given_lemma = err[:given_analyses].map(&:lemma).compact.first
      if given_lemma && DET_MEANING.key?(given_lemma) && DET_MEANING.key?(info["lemma"]) && given_lemma != info["lemma"]
        # two look-alike articles ("jeder" for "jener", owner 2026-12-19: "the hint says jede but it's jener, with no explanation"):
        # say which word was asked and what each one means
        return [ say("look_word", lemma: info["lemma"], given: given_lemma), "„#{info["lemma"]}“: #{DET_MEANING[info["lemma"]]}; „#{given_lemma}“: #{DET_MEANING[given_lemma]}.",
                 need_form(pos, err[:expected], bare) ].join(" ")
      end
      [ say("other_word", given: err[:given], what: what), say("need_word", lemma: info["lemma"], what: need_kind), need_form(pos, err[:expected], bare) ].join(" ")
    end

    DET_MEANING = { "jeder" => "alle, einer nach dem anderen (jeder Tag = alle Tage)", "jener" => "der dort, der damals (jener Tag = dieser eine Tag damals)",
                    "dieser" => "der hier (dieser Tag = heute, dieser hier)", "mancher" => "einige, nicht alle (mancher Tag)",
                    "welcher" => "die Frage nach einem (welcher Tag?)", "solcher" => "so einer (ein solcher Tag)", "derselbe" => "genau der gleiche" }.freeze

    # --- adjectives ----------------------------------------------------------------------------------------------------
    # Shape of every adjective explanation: what the learner wrote, THE RULE for this declension and case (one clear sentence with examples
    # of all genders), what it means for this word ("Hier: ..."), the correct form.
    def adj_text(err, info)
      ef = facet(info)
      decl = ef["decl"]
      kase = ef["case"]
      gn = ef["gn"]
      ending = @paradigms.adj_ending(decl, kase, gn)
      pos = pos_label(kase, gn)
      parts = []
      given_ending = adj_given_ending(err)
      if given_ending.nil?
        parts << say("not_a_form", given: err[:given])
      elsif given_ending.empty?
        parts << say("adj_bare", given: err[:given])
      else
        return nil if given_ending == ending

        parts << say("adj_ending", given: err[:given], ending: given_ending)
        parts << adj_fits_text(decl, given_ending) unless @simple || decl == "weak"
      end
      parts.concat(adj_rule_parts(decl, ending, pos, kase, gn, err, info, given_ending))
      parts.compact.join(" ")
    end

    # "" for a bare adjective, the ending for a declined form, nil when the form is no form of the adjective.
    # Ending of a typed word that is no known form of the adjective (typo, wrong stem): its last letters if they look like an ending.
    def typed_ending(word)
      fold(word)[/(en|em|er|es|e)\z/].to_s
    end

    def adj_given_ending(err)
      list = err[:given_analyses].to_a.select { |a| a.lemma == err[:expected_lemma] && a.role == :adj }
      return nil if list.empty?

      endings = list.flat_map(&:facets).filter_map { |f| @paradigms.adj_ending(f["decl"], f["case"], f["gn"]) }
      endings.first || ""
    end

    def preceding_det(slot)
      Array(@exercise.token_info).first(slot).reverse.map { |i| i.to_h.transform_keys(&:to_s) }.find { |i| i["role"] == "det" }
    end

    def adj_fits_text(decl, ending)
      cells = CASES.product(GNS).select { |c, g| @paradigms.adj_ending(decl, c, g) == ending }.map { |c, g| { case: c, gn: g } }
      cells.empty? ? nil : say("adj_fits", ctx: say("ctx_#{decl}"), ending: ending, cells: cells_text(cells))
    end

    # [rule sentence with examples, "Hier: ...", "Richtig: ..."]
    def adj_rule_parts(decl, ending, pos, kase, gn, err, info, given_ending)
      art = preceding_det(err[:slot])&.dig("form")
      adj = info["lemma"]
      rule = if decl == "strong"
        strong_rule(ending, pos, kase, gn, adj)
      else
        key = gn == "pl" ? "pl" : kase
        base = say("adj_rule.#{decl == 'weak' ? 'weak' : 'mixed'}.#{key}", art: art)
        examples_sentence(base, example_cells(decl, kase, gn), adj)
      end
      here = if decl == "strong" then nil
      elsif decl == "mixed" && %w[er es].include?(ending)
        say("adj_here_zero", pos: pos, ending: ending, art: art)
      else
        say("adj_here", pos: pos, ending: ending, not_given: given_ending.present? ? say("adj_not_given", given: given_ending) : "")
      end
      [ rule, here, say("adj_correct", expected: err[:expected]) ]
    end

    def strong_rule(ending, pos, kase, gn, adj)
      base = say("adj_rule.strong.base", pos: pos, ending: ending, like: like_text(ending, kase, gn))
      base = "#{base}. #{say('adj_rule.strong.gen_mn')}" if kase == "gen" && %w[m n].include?(gn)
      phrase = Array(@exercise.answers).first.to_s
      return "#{base}." if phrase.blank?

      @simple ? "#{base}. #{quote(phrase)}." : "#{base}: #{quote(phrase)}."
    end

    # The [case, gn] cells the rule sentence shows. Weak: all three genders in the case; plural: the case itself.
    def example_cells(decl, kase, gn)
      return [ [ "nom", "pl" ], [ kase, "pl" ] ].uniq if gn == "pl"
      return %w[m f n].map { |g| [ kase, g ] } if decl == "weak" || %w[dat gen].include?(kase)

      %w[m n f].map { |g| [ kase, g ] }
    end

    # "<rule>: „der kaputte Bus“, „die kaputte Lampe“, „das kaputte Handy“." (A1: the examples form their own short sentence)
    def examples_sentence(rule, cells, adj)
      phrases = cells.filter_map { |kase, gn| example_phrase(kase, gn, adj) }
      return "#{rule}." if phrases.empty?

      list = phrases.map { |p| quote(p) }.join(", ")
      @simple ? "#{rule}. #{list}." : "#{rule}: #{list}."
    end

    def quote(text) = "„#{text}“"

    # The phrase of this gap with another case and gender, built by the inflector from neutral example nouns that match the adjective.
    def example_phrase(kase, gn, adj)
      nouns = example_nouns(adj)
      noun = gn == "pl" ? nouns[:pl] : nouns[:sg][gn]
      spec = @gap.merge("case" => kase, "number" => gn == "pl" ? "pl" : "sg", "adj" => [ adj ], "noun" => noun)
      @inflector.inflect(spec, trap: false).variants.first
    rescue Grammar::InflectionError, ArgumentError, KeyError
      nil
    end

    EXAMPLE_NOUNS = {
      "person" => { sg: { "m" => "Kollege", "f" => "Kollegin", "n" => "Kind" }, pl: "Kollegin" },
      "food" => { sg: { "m" => "Kaffee", "f" => "Suppe", "n" => "Brot" }, pl: "Suppe" },
      "place" => { sg: { "m" => "Park", "f" => "Küche", "n" => "Büro" }, pl: "Küche" },
      "event" => { sg: { "m" => "Termin", "f" => "Besprechung", "n" => "Treffen" }, pl: "Besprechung" },
      "default" => { sg: { "m" => "Bus", "f" => "Lampe", "n" => "Handy" }, pl: "Lampe" }
    }.freeze

    def example_nouns(adj)
      fit = Array(@lexicon.adjective(adj)&.sem_fit)
      # adjectives that fit things ("rot", "neu", "kaputt") use the neutral objects; only the specialised ones switch to people, food, places, events
      return EXAMPLE_NOUNS.fetch("default") if fit.intersect?(%w[any object device])

      key = %w[person food place event].find { |k| fit.include?(k) || (k == "person" && fit.include?("role")) } || "default"
      EXAMPLE_NOUNS.fetch(key)
    end

    # "-er, wie bei „der“" / "-es, wie bei „dieses“" when an article of that case/gender ends the same way.
    def like_text(ending, kase, gn)
      der = @paradigms.article_forms("def", kase, gn).first
      dieser = @paradigms.demonstrative_forms("dieser", kase, gn).first
      word = if der == "d#{ending}" then der
      elsif dieser == "dies#{ending}" then dieser
      end
      word ? say("like", word: word) : ""
    end

    # --- nouns -----------------------------------------------------------------------------------------------------------
    def noun_text(err, info)
      noun = @lexicon.noun(info["lemma"]) or return nil
      kase = @gap["case"].to_s
      num = @gap["number"].to_s
      return nil unless CASES.include?(kase) && NOUN_NUMBERS.include?(num)

      phen = Array(info["facets"]).filter_map { |f| f.to_h.transform_keys(&:to_s)["phenomenon"] }
      pos = [ case_de(kase), (num == "pl" ? gn_de("pl") : I18n.t("grammar_terms.number.sg")) ].join(" ")
      cells = noun_cells(noun, err[:given])
      parts = []
      if cells.empty?
        parts << say("not_a_form", given: err[:given])
      else
        want = { case: kase, gn: num }
        best = best_cell(cells, want)
        return nil if best == want

        parts << noun_reading(err[:given], cells, want)
        parts << reason_sentence(kase) if best[:gn] == num && best[:case] != kase && phen.empty?
        parts << (num == "pl" ? say("plural_here", noun: noun.lemma) : say("singular_here", noun: noun.lemma)) if best[:gn] != num
      end
      parts << noun_rule(noun, kase, num, phen, pos, err)
      parts.compact.join(" ")
    end

    # [{case:, gn: "sg"|"pl"}]: the cells of the noun's paradigm that produce this surface form.
    def noun_cells(noun, given)
      key = fold(given)
      NOUN_NUMBERS.product(CASES).filter_map do |num, kase|
        next if num == "pl" && !noun.plural_form?

        forms = @inflector.noun_forms(noun, kase, num).first
        { case: kase, gn: num } if forms.any? { |f| fold(f) == key }
      rescue Grammar::InflectionError
        nil
      end
    end

    def noun_reading(given, cells, want)
      best = best_cell(cells, want)
      others = cells.uniq - [ best ]
      label = ->(c) { [ case_de(c[:case]), (c[:gn] == "pl" ? gn_de("pl") : I18n.t("grammar_terms.number.sg")) ].join(" ") }
      return say("reading", given: given, reading: label.(best)) if others.empty? || @simple

      say("reading_alt", given: given, reading: label.(best), alt: cells_text_noun(others))
    end

    def cells_text_noun(cells)
      by_num = cells.group_by { |c| c[:gn] }
      by_num.map do |num, cs|
        "#{cs.map { |c| case_de(c[:case]) }.join('/')} #{num == 'pl' ? gn_de('pl') : I18n.t('grammar_terms.number.sg')}"
      end.join(" oder ")
    end

    def noun_rule(noun, kase, num, phen, pos, err)
      expected = err[:expected]
      if num == "pl"
        base_ok = fold(err[:given]) == fold(noun.plural.to_s)
        return say("dat_pl_n", expected: expected) if phen.include?("dat_pl_n") && base_ok

        plural = say("plural_of", noun: noun.lemma, plural: noun.plural, how: say("plural_class.#{noun.plural_class}", default: ""))
        return [ plural, say("dat_pl_n", expected: expected) ].join(" ") if phen.include?("dat_pl_n")

        return plural
      end
      if fold(err[:given]) == fold(noun.plural.to_s) || noun_cells(noun, err[:given]).any? { |c| c[:gn] == "pl" }
        return say("no_ending", pos: pos, expected: expected) if fold(expected) == fold(noun.lemma)
      end
      return say("gen_s", expected: expected) if phen.include?("gen_sg_s")
      return say("ndecl", lemma: noun.lemma, expected: expected) if phen.include?("n_declension")
      return say("ndecl_nom", lemma: noun.lemma, expected: expected) if noun.n_decl && kase == "nom"
      return say("no_ending", pos: pos, expected: expected) if fold(expected) == fold(noun.lemma)

      need_form(pos, expected, false)
    end

    # --- pronouns --------------------------------------------------------------------------------------------------------
    VERB_PERSON_WORDS = { "1sg" => "ich", "2sg" => "du", "3sg" => "er/sie/es", "1pl" => "wir", "2pl" => "ihr", "3pl" => "sie/Sie" }.freeze

    # werden: what the typed form is (tense/mood and the persons it fits) and what this sentence needs.
    def verb_text(err, info)
      ef = facet(info)
      want = ef["verb_form"]
      forms = err[:given_analyses].to_a.select { |a| a.lemma == Grammar::VerbForms::LEMMA }.flat_map(&:facets).select { |f| f["verb_form"] }
      need = verb_form_label(want)
      who = ef["person"] ? say("verb_for", persons: VERB_PERSON_WORDS[ef["person"]]) : ""
      return [ say("not_a_form", given: err[:given]), say("verb_need", form: need, expected: err[:expected], who: who) ].join(" ") if forms.empty?

      given_form = forms.first["verb_form"]
      if given_form == want
        persons = forms.select { |f| f["verb_form"] == want }.filter_map { |f| VERB_PERSON_WORDS[f["person"]] }.uniq.join(", ")
        return say("verb_person", given: err[:given], persons: persons, expected: err[:expected], who: who)
      end
      reading = verb_form_label(given_form)
      persons = forms.filter_map { |f| VERB_PERSON_WORDS[f["person"]] }.uniq
      reading = "#{reading} (#{persons.join(', ')})" if persons.any? && !@simple
      [ say("verb_is", given: err[:given], reading: reading), say("verb_need", form: need, expected: err[:expected], who: who) ].join(" ")
    end

    def verb_form_label(form) = I18n.t("grammar_terms.verb_form.#{form}")

    # The relative pronoun is the article except in four places, where it is longer: Genitiv dessen / deren, Dativ Plural denen.
    # Said every time one of those is asked (owner, 2026-12-20: "it is rather confusing why suddenly Genitiv is not des, des, der, der
    # but this weird construct. Should be better communicated").
    def pron_text(err, info)
      text = pron_text_core(err, info)
      ef = facet(info)
      return text unless text && ef["pron_type"] == "relative"

      note = if ef["case"] == "gen" then say("pron_relative_long_gen")
             elsif ef["case"] == "dat" && ef["gn"] == "pl" then say("pron_relative_long_dat_pl")
             end
      [ text, note ].compact.join(" ")
    end

    def pron_text_core(err, info)
      ef = facet(info)
      type = ef["pron_type"]
      return person_pron_text(err, info, ef) if %w[personal reflexive].include?(type) && ef["person"]
      # "welche Kinder" for "wessen Kinder": welch- asks which one, wessen asks whose
      if type == "interrogative" && ef["case"] == "gen" && fold(err[:given]).start_with?("welch")
        return say("pron_interrogative_welche", given: err[:given], expected: err[:expected])
      end

      want = { case: ef["case"], gn: ef["gn"] }
      readings = err[:given_analyses].to_a.flat_map { |a| a.facets.select { |f| f["word_class"] == "pron" }.map { |f| [ a, f ] } }
      need = pron_label(type, ef["case"], ef["gn"], info["lemma"])
      return [ say("not_a_form", given: err[:given]), need_form(need, err[:expected], false) ].join(" ") if err[:given_analyses].to_a.empty?
      return nil if readings.empty?

      scored = readings.map do |a, f|
        other = a.lemma != info["lemma"] || f["pron_type"] != type
        [ (other ? 4 : 0) + (f["case"] != want[:case] ? 1 : 0) + (type != "personal" && type != "reflexive" && f["gn"] != want[:gn] ? 1 : 0), a, f ]
      end
      _score, a, f = scored.min_by(&:first)
      reading = pron_label(f["pron_type"], f["case"], f["gn"], a.lemma, err[:given])
      same = scored.select { |_s, oa, of| oa.lemma == a.lemma && of["pron_type"] == f["pron_type"] }.map(&:last)
      others = same.reject { |of| of == f }
      alt = if others.empty? || @simple then nil
      elsif f["gn"] then cells_text(others.map { |of| { case: of["case"], gn: of["gn"] } })
      else others.map { |of| case_de(of["case"]) }.uniq.join(" oder ")
      end
      sentence = alt ? say("reading_alt", given: err[:given], reading: reading, alt: alt) : say("reading", given: err[:given], reading: reading)
      parts = [ sentence ]
      if a.lemma == info["lemma"] && f["pron_type"] == type
        parts << reason_sentence(want[:case]) if f["case"] != want[:case]
        parts << gender_sentence(want[:gn]) if want[:gn] && f["gn"] != want[:gn] && type != "personal" && @exercise.head_lemma.present?
      else
        parts << pron_other_sentence(type, info["lemma"]) unless @simple
      end
      parts << need_form(need, err[:expected], false)
      parts.compact.join(" ")
    end

    # Personal and reflexive pronouns (owner decision A-38): name the subject the form belongs to ("Zu „ich“ passt „mich“ (Akkusativ)."),
    # say which person/case the learner's form really is, and give the reason for the case (the verb, the preposition).
    def person_pron_text(err, info, ef)
      subj = nominative(ef["person"])
      kase = ef["case"]
      fit = say("pron_fit", subj: subj, expected: err[:expected], case: case_de(kase))
      return [ say("not_a_form", given: err[:given]), fit ].join(" ") if err[:given_analyses].to_a.empty?

      readings = err[:given_analyses].to_a.flat_map { |a| a.facets.select { |f| f["person"] && %w[personal reflexive].include?(f["pron_type"]) } }
      return [ say("other_word_simple", given: err[:given]), fit ].join(" ") if readings.empty?

      best = readings.min_by { |f| (nominative(f["person"]) == subj ? 0 : 4) + (f["case"] == kase ? 0 : 2) + (f["pron_type"] == ef["pron_type"] ? 0 : 1) }
      same_person = nominative(best["person"]) == subj
      parts = [ fit ]
      if same_person
        if best["case"] == kase
          return nil if best["pron_type"] == ef["pron_type"]

          # right person and case, wrong kind: ihn for sich, or sich for ihn
          parts << say(ef["pron_type"] == "reflexive" ? "pron_not_reflexive" : "pron_is_reflexive", given: err[:given])
          return parts.join(" ")
        end
        parts << say("pron_case_is", given: err[:given], case: case_de(best["case"]))
      else
        owners = readings.select { |f| f["case"] == best["case"] }.map { |f| nominative(f["person"]) }
        owners = (owners + [ "man" ]).uniq if owners.include?("er") && ef["pron_type"] == "reflexive"
        parts << say("pron_person", given: err[:given], owners: owners.uniq.map { |o| "„#{o}“" }.to_sentence(two_words_connector: " oder ", last_word_connector: " oder "), subj: subj)
      end
      parts << other_readings_sentence(err[:given], readings, best)
      parts << person_pron_reason(ef, kase)
      parts.compact.join(" ")
    end

    # "ihr" is also the Dativ of "sie": the learner may have meant that reading, so the explanation says it.
    def other_readings_sentence(given, readings, best)
      return nil if @simple

      others = readings.reject { |f| f["person"] == best["person"] && f["case"] == best["case"] && f["pron_type"] == best["pron_type"] }
                       .map { |f| "#{case_de(f['case'])} von „#{nominative(f['person'])}“" }.uniq.first(3)
      others.empty? ? nil : say("pron_also", given: given, others: others.to_sentence(two_words_connector: " oder ", last_word_connector: " oder "))
    end

    def person_pron_reason(ef, kase)
      kind, id = @exercise.trigger_key.to_s.split(":", 2)
      verb = (@lexicon.verb(id) if kind == "verb")
      return say("reason_reflexive", word: verb.lemma, case: case_de(kase)) if ef["pron_type"] == "reflexive" && verb

      reason_sentence(kase)
    end

    def nominative(person) = @paradigms.pronoun(:personal, person, "nom").first

    def pron_other_sentence(type, lemma)
      case type
      when "reflexive" then say("pron_other_reflexive")
      when "relative" then say("pron_other_relative")
      when "personal" then say("pron_other_personal", lemma: lemma)
      end
    end

    def pron_label(type, kase, gn, lemma, given = nil)
      return case_de(kase) if type == "personal" && fold(lemma) == fold(given)

      say("pron_#{type}", case: case_de(kase), gn: (gn_de(gn) if gn).to_s, lemma: lemma)
    end
  end
end
