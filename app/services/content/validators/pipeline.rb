module Content
  module Validators
    # Runs the validators in order and stops at the first failure.
    class Pipeline
      Report = Struct.new(:ok, :results, :derived, :candidate, keyword_init: true) do
        def ok? = ok
        def failure = results.find { |r| !r.ok }
        def reason = failure&.reason
        def to_h = { "ok" => ok, "results" => results.map(&:to_h) }
      end

      ORDER = %w[Schema FrameConformance LexiconLevel Cliche Profanity AnswerKey Ambiguity Plausibility Dedup FrameQuota SecondPass].freeze

      def self.run(candidate, ctx)
        ctx.derived = {}
        results = []
        ORDER.each do |name|
          res = Validators.const_get(name).new.call(candidate, ctx)
          results << res
          break unless res.ok?
        end
        Report.new(ok: results.all?(&:ok?) && results.size == ORDER.size, results: results, derived: ctx.derived, candidate: candidate)
      end
    end
  end
end
