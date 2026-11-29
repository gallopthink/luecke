module Content
  module Validators
    # 10. Independent LLM verdict. Skipped (and recorded `unverified`) for mock and seed content or without a verifier.
    class SecondPass
      NAME = "second_pass".freeze
      FLAGS = %w[grammatical natural unambiguous level_ok].freeze

      def call(c, ctx)
        if ctx.source != :claude || ctx.verifier.nil?
          ctx.derived[:unverified] = true
          return Validators.pass(NAME, skipped: true)
        end

        verdict = begin
          ctx.verifier.call(c, ctx.derived)
        rescue Content::Budget::Exhausted, Content::Budget::NoPrice, Content::Generators::Claude::Error => e
          return Validators.fail!(NAME, "second_pass_unavailable", message: e.message)
        end
        v = verdict.to_h.transform_keys(&:to_s)
        failed = FLAGS.reject { |f| v[f] == true }
        extra = Array(v["other_valid_answers"])
        return Validators.fail!(NAME, "second_pass_rejected", failed: failed, other_valid_answers: extra, issues: Array(v["issues"])) if failed.any? || extra.any?

        ctx.derived[:unverified] = false
        Validators.pass(NAME, issues: Array(v["issues"]).presence)
      end
    end
  end
end
