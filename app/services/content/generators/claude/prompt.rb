module Content
  module Generators
    class Claude
      # Builds the generation prompt from a spec and its frame: the frame is the SKELETON, not the answer.
      module Prompt
        SYSTEM = <<~TXT.freeze
          You write gap-fill sentences for adult learners of German who practise articles, adjective endings, pronouns and noun forms.
          Each sentence has exactly ONE gap. The learner fills the gap with the correct inflected phrase, which they build from chips. The program derives the chips (the determiner chip is the nominative singular form of the noun's gender, e.g. die for Lampe; the chip of a personal or reflexive pronoun is the nominative personal pronoun of its person, e.g. ich for mich/mir, er for ihm/ihn, never sich); you never provide chips.
          Rules you must follow:
          - Natural, contemporary German about everyday life. Real life dominates (about 70 percent: family, friends, parties, trips, boredom, feelings, neighbours, city and region, phone and social media); work and study are the rest. Everyday feelings include negative ones (tired, annoyed, bored, sad, stressed); conflict stays mild (Mist, Quatsch, blöd, nervig, Stress, Zoff), never harsh.
          - In an informal register write the way people really talk: particles (doch, halt, eben, mal, ja), colloquial words (Kumpel, quatschen, nerven, abhängen, Zoff) and the regional words from the list in the user message. ALWAYS in standard Hochdeutsch spelling: never write dialect spelling (no ick, dit, det, wat, jut, nüscht, isch, hamse, kannste, haste) and no apostrophe contractions.
          - Never write cliche textbook sentences (the cat on the mat, Hans and Maria at the market, generic weather small talk) and avoid the banned topics listed below.
          - Plural only for things that naturally come in groups. For an individual role or object normally thought of as ONE (chef, boss, doctor, landlord, mother, father, brother, sister, partner, mayor, caretaker, sofa, heating, living room) use the singular. A plural of such a noun is allowed only when the sentence outside the gap contains a numeral or quantifier (zwei, drei, viele, mehrere, einige, alle, beide ...); verb agreement ("sie haben") or a pronoun does not justify it. Groups like colleagues, children, friends, customers, guests, neighbours, students, shoes are fine in the plural.
          - Exactly one correct answer: the sentence outside the gap must force the case of the gap. Its number (singular or plural) is shown to the
            learner as a label under the gap, so never add a relative clause or a second sentence only to show the number; the sentence just must not
            contradict that number.
          - Any second clause must have a concrete logical relation to the main clause (cause, consequence, contrast, time), never generic praise or filler: no "..., denn sie ist sehr nett", no "..., weil es nicht teuer ist", no bare "wichtig / schön / gut / praktisch / bequem" as the whole reason. A real reason is a fact ("weil sie bald Geburtstag hat", "weil er krank ist"). A pronoun in that clause must agree in gender and number with the noun it refers to. When in doubt write one clean sentence.
          - The gap holds the article/determiner, the adjectives and the noun together (for pronoun gaps just the pronoun). Nothing else may be inside the gap.
          - Use the trigger (verb, preposition or construction) given for the frame so that the case is unambiguous. For two-way prepositions the sentence must make clear whether it is about location (wo) or direction (wohin).
          - Keep the vocabulary at the requested level. At A1 a sentence has at most 15 words. Do not use profanity, politics, religion or violence.
          - Do not invent grammar: you only propose the sentence and the gap description; the answer is verified by a program and by a second reviewer.
          Always answer by calling the tool submit_sentences.
        TXT

        module_function

        def build(spec, frame, registry:, recent: [])
          topics = registry.topics
          domain = topics.domain(spec.domain || frame.domains.first)
          lines = []
          lines << "Write #{spec.count} different gap-fill sentences at level #{spec.cefr}, register #{spec.register || frame.register}."
          lines << "Target rule-context: #{spec.primary_rc} (#{registry.taxonomy.rc(spec.primary_rc)&.title_de})."
          lines << "Topic domain: #{domain.id} (#{domain.title_de}). #{domain.prompt_hint}" if domain
          lines << ""
          lines << "FRAME (skeleton to imitate, id #{frame.id}): #{frame.text}"
          lines << "Typical fillers of the frame's fixed parts: #{slot_examples(frame)}" unless frame.slots.empty?
          lines << "Trigger: kind #{frame.trigger['kind']}, id #{frame.trigger['id']}, text_de #{frame.trigger['text_de'].inspect}"
          lines << "Gap shape allowed by the frame: #{frame.gap.to_json}"
          if frame.np? && frame.number_cue["kind"] == "label"
            lines << "Number cue: #{frame.number_cue.to_json} (#{frame.number == 'pl' ? 'plural' : 'singular'} is shown as a label under the gap; add no clause to show it, the sentence only must not contradict it; answer number_cue as {kind: label, forces: #{frame.number}})"
          elsif frame.np?
            lines << "Number cue: #{frame.number_cue.to_json} (the sentence outside the gap must force #{frame.number == 'pl' ? 'plural' : 'singular'}; number_cue.text is the single word that carries the cue: the finite verb that agrees with the gap noun, or the numeral/quantifier right before the gap; number_cue.forces is sg or pl)"
          end
          if frame.np? && frame.number == "pl"
            lines << (frame.plural_cue? ? "Plural naturalness: the frame text already carries a numeral/quantifier, so even a noun that is usually singular (chef, doctor, sofa) may stand in the plural." : "Plural naturalness: the frame has no numeral/quantifier, so choose only nouns that naturally come in groups (colleagues, children, friends, customers, guests, neighbours, students); never a boss, doctor, landlord, mother, father, sofa or similar.")
          end
          lines << "Keep the frame's trigger, case and sentence pattern; vary nouns, adjectives, context and wording. Echo frame_id #{frame.id} on every item."
          lines << "Gap description format: np gaps use {type:np, case, number, det:{type[, lemma]}, adj:[lemmas], noun:<lemma id>}; pronoun gaps use {type:pron, pron_type, case, person or gn}. Nouns in the singular lemma form."
          nouns = noun_hint(frame, registry)
          lines << "Suitable nouns (lemma id, gender): #{nouns}" if nouns
          lines << "Regional words you may use (standard spelling, only where they fit): #{regional_list(registry)}" if (spec.register || frame.register) == "informal" && regional_list(registry)
          lines << ""
          lines << "Avoid these topics and cliches: #{topics.banned_topics.join('; ')}"
          lines << "Overused lemmas, do not use them as gap noun: #{topics.cliche_lemmas.join(', ')}" if topics.cliche_lemmas.any?
          avoid = spec.lexical["banned_lemmas"]
          lines << "Also avoid these lemmas (recently used): #{avoid.join(', ')}" if avoid.any?
          lines << "Recent sentences of this rule-context (do not repeat their ideas):\n#{recent.map { |r| "- #{r}" }.join("\n")}" if recent.any?
          lines << "For each sentence give sentence_before and sentence_after (the text around the gap, punctuation attached to the neighbouring word), the gap description, the full answer text, the trigger, the number cue and the lexicon lemmas used."
          { system: SYSTEM, user: lines.join("\n") }
        end

        def regional_list(registry)
          @regional ||= begin
            Grammar::Regional.load.prompt_list
          rescue StandardError
            nil
          end
        end

        def slot_examples(frame)
          frame.slots.map do |name, opts|
            sample = opts.is_a?(Hash) ? opts.values.flatten.first(2) : Array(opts).first(3)
            "{#{name}}: #{sample.join(' | ')}"
          end.join("; ")
        end

        def noun_hint(frame, registry)
          return nil unless frame.np?

          nouns = Grammar::GapEnumerator.frame_nouns(frame, registry.lexicon).first(25)
          nouns.map { |n| "#{n.id} (#{n.gender})" }.join(", ").presence
        end
      end
    end
  end
end
