module Content
  module Validators
    # 7b. Would a native speaker say it? (QA D-12) Generated content only; the linguist's seeds are exempt.
    #  mock: adjective fit and stacking, bare plurals, tail clause suits the noun and is not filler.
    #  both: plural_unnatural (low plural_affinity noun in the plural without numeral/quantifier outside the gap)
    #  claude: only the contradiction rule (stacked adjectives of the same dimension), the rest is the second pass's job.
    class Plausibility
      NAME = "plausibility".freeze

      def call(c, ctx)
        return Validators.pass(NAME, skipped: true) if %i[seed corpus].include?(ctx.source) # human-written text

        gap = c.gap
        full = "#{c.sentence_before} #{c.sentence_after}"
        # colloquial register is written in standard Hochdeutsch spelling: no "ick", "det", "jut", no apostrophe contractions
        if (dialect = Grammar::Regional.dialect_spelling(full)) || full.match?(/[[:alpha:]]['’][[:alpha:]]/)
          return Validators.fail!(NAME, "implausible", problem: "dialect_spelling:#{dialect || 'apostrophe'}")
        end
        if (noun = gap["noun"].to_s).present? && Content::Plausibility.noun_repeated?(noun, "#{c.sentence_before} #{c.sentence_after}")
          return Validators.fail!(NAME, "implausible", problem: "noun_repeated:#{noun}")
        end
        rules = Content::Plausibility.new(lexicon: ctx.lexicon, tails: ctx.registry.tails, plural_cue: ctx.registry.plural_cue)
        # a plural of an individuating noun ("den Chefs") needs a numeral/quantifier outside the gap: mock AND claude sources
        if (plural = rules.plural_problem(gap, c.sentence_with_gap))
          return Validators.fail!(NAME, "plural_unnatural", problem: plural, noun: gap["noun"])
        end
        problem = if ctx.source == :mock
          rules.adjective_problem(gap) || rules.determiner_problem(gap, ctx.registry.frames.find(c.frame_id)) || rules.tail_problem(gap, c.sentence_with_gap, ctx.registry.frames.find(c.frame_id))
        else
          rules.adjective_problem(gap.merge("noun" => nil))
        end
        problem ? Validators.fail!(NAME, "implausible", problem: problem) : Validators.pass(NAME)
      end
    end
  end
end
