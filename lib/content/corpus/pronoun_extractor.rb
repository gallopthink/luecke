module Content
  module Corpus
    # Real sentences for the personal-pronoun rule-contexts (PRON.PERS.AKK/DAT.*): a pronoun form that only exists in one case (mir, dir, ihm, ihnen,
    # mich, dich, ihn) or that is decided by the sentence (uns/euch after a verb or preposition that governs exactly one case) becomes the gap.
    # The chip shows the person (er, wir ...), so the sentence needs no antecedent; ihm is read as 3sg_m (the chip makes it clear). Proven against OUR
    # engine: the Inflector must reproduce the surface form.
    class PronounExtractor < Extractor
      # surface form => [persons, cases it can be]; ambiguous persons (sie, es, ihr) are left out on purpose
      FORMS = {
        "mir" => [ "1sg", %w[dat] ], "dir" => [ "2sg", %w[dat] ], "ihm" => [ "3sg_m", %w[dat] ], "ihnen" => [ "3pl", %w[dat] ],
        "mich" => [ "1sg", %w[akk] ], "dich" => [ "2sg", %w[akk] ], "ihn" => [ "3sg_m", %w[akk] ],
        "uns" => [ "1pl", %w[akk dat] ], "euch" => [ "2pl", %w[akk dat] ]
      }.freeze

      # reflexive pronoun by subject: "Ich freue mich", "Er hat sich beeilt" (person "3" for er/sie/es/man/sie)
      REFL_SUBJECT = { "ich" => "1sg", "du" => "2sg", "er" => "3sg_m", "sie" => nil, "es" => "3sg_n", "wir" => "1pl", "ihr" => "2pl" }.freeze
      SICH = { "akk" => "sich", "dat" => "sich" }.freeze
      REFL_FORM = { "1sg" => { "akk" => "mich", "dat" => "mir" }, "2sg" => { "akk" => "dich", "dat" => "dir" }, "3sg_m" => SICH, "3sg_f" => SICH, "3sg_n" => SICH,
                    "3pl" => SICH, "1pl" => { "akk" => "uns", "dat" => "uns" }, "2pl" => { "akk" => "euch", "dat" => "euch" } }.freeze
      MODALS = %w[muss musst müssen müsst kann kannst können könnt will willst wollen wollt möchte möchtest möchten möchtet soll sollst sollen sollt darf darfst dürfen dürft].freeze
      REFL_IRREGULAR = { "treffen" => %w[treffe triffst trifft treffen], "kaufen" => %w[kaufe kaufst kauft kaufen] }.freeze
      # waschen takes the accusative ("Ich wasche mich") and the dative ("Ich wasche mir die Hände"): the case would be a guess
      SEPARABLE_REFL = %w[anmelden vorbereiten ansehen vorstellen waschen].freeze

      # sentence -> [Hit] (at most one per sentence: the first pronoun that is decided)
      def extract(sentence)
        toks = sentence.split(/\s+/).reject(&:empty?)
        words = toks.map { |t| t[PUNCT, 1].to_s }
        refl = reflexive_hit(sentence, toks, words)
        return [ refl ] if refl

        words.each_with_index do |w, i|
          hit = hit_at(sentence, toks, words, i, w)
          return [ hit ] if hit
        end
        []
      end

      private

      def reflexive_verbs
        @reflexive_verbs ||= @lex.verbs.each_with_object(Hash.new { [] }) do |v, h|
          next unless v.lemma.start_with?("sich ")

          kase = Array(v.governs).first&.then { |g| g["case"] || g[:case] }
          bare = v.lemma.delete_prefix("sich ")
          next unless %w[akk dat].include?(kase) && !SEPARABLE_REFL.include?(bare)

          (REFL_IRREGULAR[bare] || forms(bare)).each { |f| h[f] |= [ { id: v.id, lemma: v.lemma, kase: kase, bare: bare } ] }
          h[bare] |= [ { id: v.id, lemma: v.lemma, kase: kase, bare: bare, infinitive: true } ]
        end
      end

      # "<subject> <verb> <refl>" or "<subject> <modal> <refl> <infinitive>"; the person comes from the subject pronoun
      def reflexive_hit(sentence, toks, words)
        subject = words[0].to_s.downcase
        return nil unless REFL_SUBJECT.key?(subject)

        person = REFL_SUBJECT[subject]
        direct = reflexive_verbs[words[1].to_s.downcase].reject { |c| c[:infinitive] }.first
        modal = MODALS.include?(words[1].to_s.downcase) && reflexive_verbs[words[3].to_s.downcase].find { |c| c[:infinitive] }
        verb = direct || modal or return nil
        # "sie" is 3sg_f or 3pl: the verb form decides ("Sie freut sich" / "Sie freuen sich")
        person ||= (direct ? words[1] : words[1]).to_s.downcase.match?(/(en|n)\z/) && !MODALS.include?(words[1].to_s.downcase) || %w[müssen können wollen möchten sollen dürfen].include?(words[1].to_s.downcase) ? "3pl" : "3sg_f"
        idx = 2
        kase = verb[:kase]
        surface = REFL_FORM.dig(person, kase)
        return nil unless words[idx] == surface

        gap = { "type" => "pron", "pron_type" => "reflexive", "case" => kase, "person" => person }
        return nil unless produces?(gap, surface)

        name = kase == "dat" ? "Dativ" : "Akkusativ"
        trigger = { "kind" => "verb", "id" => verb[:id], "text_de" => "Bei „#{verb[:lemma]}“ steht „sich“ im #{name}." }
        before = toks[0...idx].join(" ")
        trailing = toks[idx][/[.,;:!?)“"']+\z/].to_s
        after = [ trailing, toks[(idx + 1)..].join(" ") ].reject(&:empty?).join(" ").sub(/\A([.,;:!?)“"']+) /, '\1 ')
        Hit.new(sentence: sentence, before: before, after: after, surface: surface, gap: gap, trigger: trigger, why: "reflexive")
      end

      def hit_at(sentence, toks, words, i, word)
        person, cases = form_for(word, i)
        return nil unless person
        return nil if i.zero? # the first word is capitalised anyway; a sentence-initial pronoun is not decided by a verb before it

        return nil if reflexive?(words, i, word) # "Ich schäme mich", "Wir kennen uns": that is the reflexive rule-context, not this one

        kase, trigger = decide_case(words, i, cases)
        return nil unless kase

        gap = { "type" => "pron", "pron_type" => "personal", "case" => kase, "person" => person }
        return nil unless produces?(gap, word)

        before = toks[0...i].join(" ")
        trailing = toks[i][/[.,;:!?)“"']+\z/].to_s
        after = [ trailing, toks[(i + 1)..].join(" ") ].reject(&:empty?).join(" ").sub(/\A([.,;:!?)“"']+) /, '\1 ')
        return nil if misread?(trigger, after)

        Hit.new(sentence: sentence, before: before, after: after, surface: word, gap: gap, trigger: trigger, why: trigger["kind"])
      end

      # same guards as the noun-phrase extractor (owner audit 2026-11-28): "um/ohne ... zu", separable verbs, "mögen" as a modal, zu-infinitives
      def misread?(trigger, after)
        k = Extractor
        if trigger["kind"] == "prep"
          k::ZU_CONJ.include?(trigger["id"]) && k.zu_infinitive?(after)
        elsif trigger["kind"] == "verb" && !trigger["text_de"].to_s.start_with?("Bei ")
          after !~ /\A[.,;:!?]/ && k.clause_particle?(after) || k.zu_infinitive?(after) || (trigger["id"] == "mögen" && k.modal_moegen?(after))
        else
          false
        end
      end

      SUBJECT_OF = { "mir" => "ich", "mich" => "ich", "dir" => "du", "dich" => "du", "uns" => "wir", "euch" => "ihr" }.freeze

      def reflexive?(words, i, word)
        subject = SUBJECT_OF[word]
        subject && words[0...i].any? { |w| w.downcase == subject }
      end

      def form_for(word, i)
        return [ "formal", %w[dat] ] if word == "Ihnen" && i.positive?

        FORMS[word]
      end

      def decide_case(words, i, cases)
        prev = words[i - 1]
        if (p = @preps[prev.to_s.downcase]) && p.governs.size == 1 && cases.include?(p.governs.first)
          kase = p.governs.first
          return [ kase, { "kind" => "prep", "id" => p.id, "text_de" => "Nach „#{p.id}“ steht #{{ 'akk' => 'der Akkusativ', 'dat' => 'der Dativ', 'gen' => 'der Genitiv' }[kase]}." } ]
        end
        cases.each do |kase|
          v = verb_trigger(words, i, [ kase ], words[(i + 1)..] || []) or next
          who = v[:role] == "person" ? "Die Person" : "Das Objekt"
          name = kase == "dat" ? "Dativ" : "Akkusativ"
          return [ kase, { "kind" => "verb", "id" => v[:id], "text_de" => "„#{v[:lemma]}“ verlangt immer den #{name}: #{who} steht im #{name}." } ]
        end
        nil
      end

      def produces?(gap, word)
        @inf.inflect(gap, trap: false).variants.include?(word)
      rescue StandardError
        false
      end
    end
  end
end
