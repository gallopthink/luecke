module Content
  # One batch for one spec, or an on-demand request for one rule-context (docs/02-architecture.md 6.7).
  #
  #   Content::TopUpJob.perform_later(spec.to_h, "claude")                         from the scan job
  #   Content::TopUpJob.perform_later(rc_code: "ART.DAT.M.DEF", count: nil, reason: "low_supply")   from Learning::TopUp (selector fallback)
  #
  # Concurrency 1 per rule-context so two triggers cannot double-spend; the on-demand form also honours a cooldown so a burst of
  # supply fallbacks buys one batch, not one per request.
  class TopUpJob < ApplicationJob
    COOLDOWN = 10.minutes

    queue_as :default
    limits_concurrency to: 1, duration: 15.minutes, key: lambda { |*args|
      h = args.find { |a| a.is_a?(Hash) } || {}
      h["primary_rc"] || h[:primary_rc] || h["rc_code"] || h[:rc_code] || "all"
    }

    def perform(spec_hash = nil, provider = nil, rc_code: nil, count: nil, reason: nil)
      top_up = Content::TopUp.new
      chosen = (provider || top_up.provider)&.to_sym
      return unless chosen

      specs = if spec_hash
        [ Content::Spec.from_h(spec_hash) ]
      else
        return if rc_code.blank? || recently_topped_up?(rc_code)

        top_up.plan_for(rc_code, provider: chosen, count: count).tap do |planned|
          Rails.logger.warn("topup: frames exhausted for #{rc_code} (linguist to-do, reason #{reason})") if planned.empty? && top_up.exhausted.any?
        end
      end
      top_up.run(specs, provider: chosen) if specs.any?
    end

    private

    def recently_topped_up?(rc_code)
      rc = ::RuleContext.find_by(code: rc_code) or return true
      ::GenerationRun.where(kind: "topup", rule_context_id: rc.id, started_at: (Time.current - COOLDOWN)..).exists?
    end
  end
end
