module Api
  module V1
    module Admin
      class TopupController < Api::V1::BaseController
        before_action :require_admin!

        # Queues a top-up of one rule-context (rc_code) or a scan of every rule-context below the low-water mark. The job itself
        # decides the provider (claude within the budget, else mock) unless one is requested; a 10-minute cooldown per rule-context
        # applies (Content::TopUpJob).
        def create
          rc_code = params[:rc_code].presence
          raise AppError.validation({ rc_code: [ I18n.t("errors.messages.inclusion") ] }, codes: { rc_code: [ "inclusion" ] }) if rc_code && !::RuleContext.exists?(code: rc_code.to_s)

          count = params.key?(:count) ? Integer(params[:count].to_s, 10, exception: false) : 8
          raise AppError.validation({ count: [ I18n.t("errors.messages.invalid") ] }, codes: { count: [ "invalid" ] }) unless count&.between?(1, 40)

          provider = params[:provider].presence || "auto"
          raise AppError.validation({ provider: [ I18n.t("errors.messages.inclusion") ] }) unless %w[auto claude mock].include?(provider)

          if rc_code
            Content::TopUpJob.perform_later(nil, provider == "auto" ? nil : provider, rc_code: rc_code.to_s, count: count, reason: "admin")
          else
            Content::TopUpScanJob.perform_later
          end
          render json: { enqueued: 1, budget: GenerationRunPresenter.budget }, status: :accepted
        end
      end
    end
  end
end
