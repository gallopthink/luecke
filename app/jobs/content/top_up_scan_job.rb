module Content
  # Every 30 minutes: find rule-contexts whose unseen supply for the learners who need them is below the low-water mark.
  class TopUpScanJob < ApplicationJob
    queue_as :default

    def perform
      top_up = Content::TopUp.new
      provider = top_up.provider
      return unless provider

      plan = top_up.plan(Time.current, provider: provider)
      Rails.logger.warn("topup: frames exhausted for #{plan.exhausted.join(', ')} (linguist to-do)") if plan.exhausted.any?
      plan.specs.each { |spec| Content::TopUpJob.perform_later(spec.to_h, provider.to_s) }
    end
  end
end
