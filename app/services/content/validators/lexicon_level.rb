module Content
  module Validators
    # 3. Gap lemmas inside the level window, known words not above the vocabulary ceiling, unknown-word ratio.
    class LexiconLevel
      NAME = "lexicon_level".freeze

      def call(c, ctx)
        topics = ctx.registry.topics
        extra = topics.gap_extra_levels
        limit = ctx.lvl(c.cefr) + extra
        g = c.gap
        if g["type"] == "np"
          noun = ctx.lexicon.noun(g["noun"])
          return fail_("unknown_noun", noun: g["noun"]) unless noun
          return fail_("noun_too_hard", noun: noun.id, cefr: noun.cefr) if ctx.lvl(noun.cefr) > limit

          Array(g["adj"]).each do |a|
            adj = ctx.lexicon.adjective(a)
            return fail_("unknown_adjective", adjective: a) unless adj
            return fail_("adjective_too_hard", adjective: a, cefr: adj.cefr) if ctx.lvl(adj.cefr) > limit
          end
        end
        banned = ctx.spec ? ctx.spec.lexical["banned_lemmas"] : []
        hit = (c.lemmas + [ g["noun"] ].compact).find { |l| banned.include?(l) }
        return fail_("banned_lemma", lemma: hit) if hit

        return Validators.pass(NAME, skipped: "#{ctx.source} text is linguist-written") unless ctx.source == :claude

        ceiling = ctx.lvl(topics.vocab_ceiling(c.cefr))
        tokens = "#{c.sentence_before} #{c.sentence_after}".scan(/[[:alpha:]]+(?:-[[:alpha:]]+)*/)
        unknown = 0
        tokens.each do |tok|
          capital = tok.match?(/\A\p{Lu}/)
          analyses = ctx.inflector.analyze(tok)
          if analyses.empty?
            unknown += 1 unless capital # names and unlisted nouns are not evidence of a hard sentence
            next
          end
          levels = analyses.filter_map do |an|
            case an.role
            when :noun then ctx.lexicon.noun(an.lemma)&.cefr if capital
            when :adj then ctx.lexicon.adjective(an.lemma)&.cefr unless capital
            end
          end
          level = levels.min_by { |l| ctx.lvl(l) }
          return fail_("vocab_above_ceiling", word: tok, cefr: level) if level && ctx.lvl(level) > ceiling
        end
        ratio = tokens.empty? ? 0.0 : unknown.fdiv(tokens.size)
        max = ctx.settings[:unknown_word_ratio_max]
        return fail_("too_many_unknown_words", ratio: ratio.round(2)) if ratio > max

        Validators.pass(NAME, unknown_ratio: ratio.round(2))
      end

      private

      def fail_(reason, **d) = Validators.fail!(NAME, "lexicon_#{reason}", **d)
    end
  end
end
