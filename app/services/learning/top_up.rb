module Learning
  # The selector's one outbound call to the content pipeline: ask for more sentences for a rule-context.
  # Content::TopUpJob (pipeline step 4) is de-duplicated per rc_code by its concurrency limit, so firing on every
  # supply fallback is safe. Without the job class (early builds, tests) the request is only logged.
  module TopUp
    module_function

    # reason: "low_supply" (unseen supply under the low-water mark) or "variety_relaxed" (a supply-caused relaxation).
    # Frame exhaustion never calls this: more sentences of the same frames would not help and would burn budget.
    def request(rc_code:, reason:)
      Rails.logger.info({ event: "topup_requested", rc: rc_code, reason: reason }.to_json)
      return false unless defined?(Content::TopUpJob)

      Content::TopUpJob.perform_later(rc_code: rc_code, count: nil, reason: reason)
      true
    end
  end
end
