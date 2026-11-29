module Content
  module Validators
    # 4. Banned frames, banned lemmas, cliche lemmas over their max share of the RC's pool.
    class Cliche
      NAME = "cliche".freeze

      def call(c, ctx)
        topics = ctx.registry.topics
        full = c.sentence_with(c.claimed_answers.first.to_s)
        return Validators.fail!(NAME, "cliche_banned_frame") if topics.banned_frame?(full)

        cliche = (c.lemmas + [ c.gap["noun"] ]).compact.select { |l| topics.cliche?(l) }
        if cliche.any? && ctx.spec
          items = ctx.view.items_for_rc(ctx.spec.primary_rc)
          total = items.size + 1
          with = items.count { |i| Array(i[:lemmas]).any? { |l| topics.cliche?(l) } } + 1
          return Validators.fail!(NAME, "cliche_over_share", lemmas: cliche, share: (with.fdiv(total)).round(2)) if total >= 6 && with.fdiv(total) > topics.cliche_max_share
        end
        Validators.pass(NAME, cliche_lemmas: cliche.presence)
      end
    end
  end
end
