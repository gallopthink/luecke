module Content
  module Corpus
    # Finds noun phrases (determiner? adjective* noun) in real German sentences and proves them against OUR engine: a phrase is kept only when
    # Inflector.inflect(spec) reproduces the surface text exactly and the case is decided by the sentence (unique form, a governing
    # preposition, or a recognised verb). Prototype (preview only): nothing is written to the database.
    class Extractor
      Hit = Struct.new(:sentence, :before, :after, :surface, :gap, :trigger, :why, keyword_init: true)

      CASES = %w[nom akk dat gen].freeze
      NUMBERS = %w[sg pl].freeze
      PROXY = { "m" => "Mann", "f" => "Frau", "n" => "Kind" }.freeze
      DET_SPECS = [ { "type" => "def" }, { "type" => "indef" }, { "type" => "neg" }, { "type" => "none" },
                    *%w[mein dein sein ihr unser euer].map { |l| { "type" => "poss", "lemma" => l } },
                    *%w[dieser jeder jener welcher].map { |l| { "type" => "dem", "lemma" => l } } ].freeze
      SEIN = %w[ist sind war waren bin bist seid].freeze
      SUBJ_PRON = %w[ich du er sie es wir ihr man].freeze
      SUBCONJ = %w[dass weil wenn ob da obwohl bevor nachdem damit sobald falls].freeze
      # strong / irregular stems: present (ich, du, er), past stem. Weak verbs are conjugated by rule.
      IRREGULAR = {
        "sehen" => { pres: %w[sehe siehst sieht], past: "sah" }, "nehmen" => { pres: %w[nehme nimmst nimmt], past: "nahm" },
        "lesen" => { pres: %w[lese liest liest], past: "las" }, "helfen" => { pres: %w[helfe hilfst hilft], past: "half" },
        "geben" => { pres: %w[gebe gibst gibt], past: "gab" }, "raten" => { pres: %w[rate rätst rät], past: "riet" },
        "haben" => { pres: %w[habe hast hat], past: "hatte" }, "mögen" => { pres: %w[mag magst mag], past: "mochte" },
        "finden" => { pres: %w[finde findest findet], past: "fand" }, "trinken" => { pres: %w[trinke trinkst trinkt], past: "trank" },
        "kennen" => { pres: %w[kenne kennst kennt], past: "kannte" }, "bringen" => { pres: %w[bringe bringst bringt], past: "brachte" },
        "folgen" => { pres: %w[folge folgst folgt], past: "folgte" }, "gefallen" => { pres: %w[gefalle gefällst gefällt], past: "gefiel" },
        "gehören" => { pres: %w[gehöre gehörst gehört], past: "gehörte" }, "verzeihen" => { pres: %w[verzeihe verzeihst verzeiht], past: "verzieh" },
        "beneiden" => { pres: %w[beneide beneidest beneidet], past: "beneidete" }, "vermeiden" => { pres: %w[vermeide vermeidest vermeidet], past: "vermied" }
      }.freeze
      PUNCT = /\A[„“"'(]*(.*?)[.,;:!?)“"']*\z/

      # --- misreads: the case is right but the trigger is not (owner audit 2026-11-28) -------------------------------------------------
      # A past participle / infinitive after "haben": the object belongs to that verb ("Ich habe den Zug verpasst"), not to "haben".
      PARTICIPLE = /\Age\p{L}+(t|en)\z|\p{L}+iert\z|\Azu\p{L}+|\A(ab|an|auf|aus|ein|mit|vor|zu|zurück|weg|nach|um|fest|los|durch|her|hin|heim|weiter)ge\p{L}+(t|en)\z|\A(be|ver|er|ent|zer|emp|miss)\p{L}{2,}t\z/
      # Time words in the accusative without a preposition are an adverbial ("Sie trinkt jeden Tag Tee"), not the verb's object.
      TIME_NOUNS = %w[Jahr Woche Tag Monat Abend Morgen Nachmittag Vormittag Mittag Sommer Winter Frühling Herbst Wochenende Mal Moment Nacht
                      Stunde Minute Sekunde Sonntag Montag Dienstag Mittwoch Donnerstag Freitag Samstag Semester Jahrhundert Jahrzehnt].freeze
      # A particle at the end of the clause makes it a separable verb ("Er nahm den Job an" = annehmen, not nehmen).
      PARTICLES = %w[an auf aus ab ein mit zu vor nach zurück weg fest los um durch her hin heim fort weiter teil statt kennen zusammen
                     frei heraus hinaus herein hinein herum entgegen vorbei zurecht fern hoch nieder].freeze

      # "um / ohne / statt ... zu + Infinitiv" is a conjunction: the noun is the object of the infinitive ("um den Zug zu kriegen"), not governed by "um".
      ZU_CONJ = %w[um ohne statt anstatt].freeze

      def self.clause_after(after) = after.to_s.sub(/\A\s*[,;:]?/, "").split(/[.,;:!?–]/).first.to_s

      def self.zu_infinitive?(after) = clause_after(after).match?(/(?<!\p{L})zu\s+\p{L}+en(?!\p{L})|(?<!\p{L})\p{Ll}+zu\p{Ll}+en(?!\p{L})/)

      # "Ich mag den Satz nicht übersetzen": "mögen" as a modal verb, the object belongs to the infinitive at the end of the clause.
      def self.modal_moegen?(after)
        words = clause_after(after).scan(/\p{L}+/)
        last = words.last.to_s
        last.match?(/\A\p{Ll}\p{L}+en\z/) && !last.end_with?("sten") && words[-2] != "zu"
      end

      NOT_PARTICIPLE = %w[vielleicht überhaupt insgesamt zuletzt zunächst meistens höchst nächst spätest jedenfalls].freeze

      def self.auxiliary_haben?(rest_words)
        rest_words.any? do |w|
          w.match?(PARTICIPLE) || (w.match?(/\p{L}+en\z/) && !w.match?(/\A\p{Lu}/)) ||
            (w.match?(/\A\p{Ll}\p{L}{5,}t\z/) && !NOT_PARTICIPLE.include?(w)) # überlebt, fertiggestellt, kaputtgemacht, vollendet
        end
      end

      def self.time_adverbial?(gap)
        g = gap.to_h.transform_keys(&:to_s)
        return false unless g["case"] == "akk" && TIME_NOUNS.include?(g["noun"].to_s)

        det = g["det"].to_h.transform_keys(&:to_s)
        %w[dem none indef].include?(det["type"].to_s) # jeden Tag, diesen Sommer, Sommer, eine Stunde (einen langen Tag haben stays: def/poss are rare here)
      end

      # the last word of the clause that follows the gap ("an" in "Er nahm den Job an, ohne ..."); after: the text after the gap
      def self.clause_particle?(after) = PARTICLES.include?(clause_after(after).scan(/\p{L}+/).last.to_s)

      def initialize(registry: Grammar::Registry.current)
        @reg = registry
        @inf = registry.inflector
        @lex = registry.lexicon
        build_indices
      end

      attr_reader :noun_forms, :det_forms, :adj_forms

      # sentence -> [Hit]
      def extract(sentence)
        toks = sentence.split(/\s+/).reject(&:empty?)
        words = toks.map { |t| t[PUNCT, 1].to_s }
        hits = []
        words.each_with_index do |w, i|
          next unless @noun_forms.key?(w)

          hit = np_at(sentence, toks, words, i)
          hits << hit if hit
        end
        hits
      end

      private

      def build_indices
        @noun_forms = Hash.new { [] }
        @lex.nouns.each do |n|
          CASES.product(NUMBERS).each do |kase, num|
            next if num == "pl" && !n.plural_form?

            g = { "type" => "np", "case" => kase, "number" => num, "det" => { "type" => num == "pl" || n.singular_only ? "none" : "def" }, "adj" => [], "noun" => n.id }
            form = begin; @inf.inflect(g).variants.first.to_s.split.last; rescue StandardError; nil; end
            @noun_forms[form] |= [ n.id ] if form
          end
        end
        @det_forms = Hash.new { [] }
        DET_SPECS.each do |det|
          next if det["type"] == "none"

          PROXY.each do |gender, noun|
            CASES.product(NUMBERS).each do |kase, num|
              g = { "type" => "np", "case" => kase, "number" => num, "det" => det, "adj" => [], "noun" => noun }
              w = begin; @inf.inflect(g).variants.first.to_s.split.first; rescue StandardError; nil; end
              @det_forms[w] |= [ det ] if w && !prep_word?(w)
            end
          end
        end
        @adj_forms = Hash.new { [] }
        @lex.adjectives.each do |a|
          DET_SPECS.first(4).each do |det|
            PROXY.each_value do |noun|
              CASES.product(NUMBERS).each do |kase, num|
                g = { "type" => "np", "case" => kase, "number" => num, "det" => det, "adj" => [ a.lemma ], "noun" => noun }
                w = begin; v = @inf.inflect(g).variants.first.to_s.split; v[det["type"] == "none" ? 0 : 1]; rescue StandardError; nil; end
                @adj_forms[w] |= [ a.lemma ] if w && !prep_word?(w)
              end
            end
          end
        end
        build_verb_forms
        @preps = @lex.prepositions.reject(&:two_way).to_h { |p| [ p.lemma, p ] }
      end

      # finite forms (present 1sg/2sg/3sg/pl, past) of lexicon verbs governing exactly ONE object case (akk or dat); no reflexive, no separable
      # (their finite form stands apart from the verb) and no sein/werden/bleiben.
      def build_verb_forms
        @verb_forms = Hash.new { [] }
        @lex.verbs.each do |v|
          cases = Array(v.governs).map { |g| g["case"] || g[:case] }.uniq
          next unless cases.size == 1 && %w[akk dat].include?(cases.first)

          lemma = v.lemma
          next if lemma.start_with?("sich ")
          next if SEPARABLE.include?(lemma)

          forms(lemma).each { |f| @verb_forms[f] |= [ { id: v.id, lemma: lemma, kase: cases.first, role: Array(v.governs).first["role"] || Array(v.governs).first[:role] } ] }
        end
      end

      SEPARABLE = %w[einladen vorbereiten anrufen zuhören zustimmen auffallen absagen ausfüllen einstellen].freeze

      def forms(lemma)
        irr = IRREGULAR[lemma]
        stem = lemma.sub(/e?n\z/, "")
        e = stem.match?(/[dt]\z/) || stem.match?(/[^aeiouäöüylrhmn][mn]\z/) ? "e" : ""
        pres = irr ? irr[:pres] : [ "#{stem}e", "#{stem}#{e}st", "#{stem}#{e}t" ]
        out = pres + [ lemma, "#{stem}#{e}t" ]
        base = irr ? irr[:past] : "#{stem}#{e}te"
        out += irr && !base.end_with?("te") ? [ base, "#{base}st", "#{base}en", "#{base}t" ] : [ base, "#{base}st", "#{base}n", "#{base}t" ]
        out -= %w[lasst] if lemma == "lesen" # "lasst uns reden" is lassen (du lasest)
        out.uniq
      end

      # the finite verb right before the phrase, with a nominative pronoun as its subject ("Ich helfe dem Mann"); one single object case.
      def verb_trigger(words, start, cases, rest = [])
        return if start < 2

        subj = words[start - 2].to_s.downcase
        return unless SUBJ_PRON.include?(subj) || (subj == "sie" || words[start - 2] == "Sie")

        cands = @verb_forms[words[start - 1].to_s.downcase]
        return unless cands.size == 1 # a form shared by two verbs is not decided here

        v = cands.first
        # "haben" is mostly an auxiliary ("Du hast dem Patienten den Teufel ausgetrieben"): the object can belong to the participle
        return if v[:lemma] == "haben" && self.class.auxiliary_haben?(rest)

        return unless cases.include?(v[:kase])
        return if v[:kase] == "dat" && cases != [ "dat" ] # a dative verb followed by something that could also be nominative/accusative

        v
      end

      def prep_word?(word) = @lex.prepositions.any? { |pr| pr.lemma == word.downcase }

      def np_at(sentence, toks, words, i)
        noun_id = @noun_forms[words[i]].first
        best = nil
        (0..3).each do |len|
          start = i - len
          break if start.negative?

          span = words[start..i]
          specs = specs_for(span, noun_id) or next
          matches = match_specs(specs, span, start.zero?)
          next if matches.empty?

          best = { start: start, matches: matches, span: span }
        end
        return unless best

        start = best[:start]
        prev = start.zero? ? nil : words[start - 1]
        return if prev && (@det_forms.key?(prev) || @adj_forms.key?(prev)) # truncated NP

        decide(sentence, toks, words, best, i, prev)
      end

      def specs_for(span, noun_id)
        head = span[0...-1]
        dets = head.empty? ? [ { "type" => "none" } ] : (@det_forms[head[0]].presence || [ { "type" => "none" } ])
        adj_tokens = dets.any? { |d| d["type"] != "none" } && @det_forms.key?(head[0]) ? head[1..] : head
        adjs = adj_tokens.map { |t| @adj_forms[t].first }
        return nil if adjs.any?(&:nil?) || adjs.size > 2
        return nil if !head.empty? && !@det_forms.key?(head[0]) && adj_tokens.size != head.size

        dets.map { |d| { det: d, adj: adjs, noun: noun_id } }
      end

      def match_specs(specs, span, initial)
        text = span.join(" ")
        found = []
        specs.each do |s|
          CASES.product(NUMBERS).each do |kase, num|
            g = { "type" => "np", "case" => kase, "number" => num, "det" => s[:det], "adj" => s[:adj], "noun" => s[:noun] }
            key = [ s[:det], s[:adj], s[:noun], kase, num ]
            v = (@variant_cache ||= {}).fetch(key) { @variant_cache[key] = begin; @inf.inflect(g).variants; rescue StandardError; [] end }
            ok = v.any? { |x| x == text || (initial && x.sub(/\A./) { |c| c.downcase } == text.sub(/\A./) { |c| c.downcase }) }
            found << g if ok
          end
        end
        found
      end

      def decide(sentence, toks, words, best, i, prev)
        cases = best[:matches].map { |g| g["case"] }.uniq
        gap = best[:matches].first
        why = nil
        trigger = nil
        before = toks[0...best[:start]].join(" ")
        after = toks[(i + 1)..].join(" ")
        trailing = toks[i][/[.,;:!?)“"']+\z/].to_s
        after = [ trailing, after ].reject(&:empty?).join(" ").sub(/\A([.,;:!?)“"']+) /, '\1 ')
        if (p = prev && @preps[prev.downcase])
          # bis/seit/während are also conjunctions ("Bis die Sitzung endete"): a preposition only when the phrase is not followed by a finite verb
          if %w[bis seit während].include?(prev.downcase)
            nxt = toks[i + 1]
            return unless toks[i].match?(/[.,;:!?]\z/) || nxt.nil? || prep_word?(nxt) || %w[und oder].include?(nxt)
          end
          kase = p.governs.first
          return unless cases.include?(kase) && p.governs.size == 1
          return if ZU_CONJ.include?(prev.downcase) && self.class.zu_infinitive?(after)

          gap = best[:matches].find { |g| g["case"] == kase }
          trigger = { "kind" => "prep", "id" => p.id }
          why = "after #{prev}"
        elsif (v = verb_trigger(words, best[:start], cases, words[(i + 1)..] || []))
          gap = best[:matches].find { |g| g["case"] == v[:kase] }
          return if self.class.time_adverbial?(gap) || (toks[i] !~ /[.,;:!?]\z/ && self.class.clause_particle?(after))
          return if v[:lemma] == "mögen" && self.class.modal_moegen?(after)
          return if self.class.zu_infinitive?(after) # "Du brauchst uns nicht zu danken": the pronoun belongs to the infinitive

          who = v[:role] == "person" ? "Die Person" : "Das Objekt"
          trigger = { "kind" => "verb", "id" => v[:id], "text_de" => "„#{v[:lemma]}“ verlangt immer den #{v[:kase] == 'dat' ? 'Dativ' : 'Akkusativ'}: #{who} steht im #{v[:kase] == 'dat' ? 'Dativ' : 'Akkusativ'}." }
          why = "after verb #{v[:lemma]}"
        elsif cases.size == 1
          kase = cases.first
          gap = best[:matches].first
          case kase
          when "nom"
            sein = prev && SEIN.include?(prev.downcase)
            # only a subject that opens the sentence is decided here: a predicate noun after "sein" takes its number from the speaker, not from the verb
            return unless (best[:start].zero? || (prev && SUBCONJ.include?(prev.downcase))) && !sein
            trigger = { "kind" => "construction", "id" => "subjekt" }
            why = "unique nominative"
          when "gen"
            return unless prev && @noun_forms.key?(prev) # genitive attribute right after a noun
            trigger = { "kind" => "construction", "id" => "genitivattribut" }
            why = "genitive attribute"
          else
            return # akk/dat without preposition needs a recognised verb: next iteration
          end
        else
          return
        end
        Hit.new(sentence: sentence, before: before, after: after, surface: best[:span].join(" "), gap: gap, trigger: trigger, why: why)
      end
    end
  end
end
