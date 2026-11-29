module Content
  module Validators
    # 9. No frame may account for more than 15% of an RC's pool (diversity). Seeds are checked by grammar:check instead.
    class FrameQuota
      NAME = "frame_quota".freeze

      def call(_c, ctx)
        return Validators.pass(NAME, skipped: "seed") if %i[seed corpus].include?(ctx.source)

        d = ctx.derived
        counts = ctx.view.frame_counts(d[:primary_rc])
        total = counts.values.sum + 1
        mine = counts.fetch(d[:frame_id], 0) + 1
        limit = Grammar::FrameConformance.share_limit(total)
        # the limit uses the configured share, not only the constant 15%
        limit = [ 1, (ctx.settings[:frame_share_max] * total).floor ].max
        return Validators.fail!(NAME, "frame_quota", frame_id: d[:frame_id], count: mine, limit: limit) if mine > limit

        Validators.pass(NAME)
      end
    end
  end
end
