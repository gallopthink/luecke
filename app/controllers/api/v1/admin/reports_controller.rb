module Api
  module V1
    module Admin
      class ReportsController < Api::V1::BaseController
        before_action :require_admin!

        def index
          kind = params[:kind].presence || "sentence"
          status = params[:status].presence || "open"
          raise AppError.validation({ kind: [ I18n.t("errors.messages.inclusion") ] }) unless %w[sentence name].include?(kind)
          raise AppError.validation({ status: [ I18n.t("errors.messages.inclusion") ] }) unless %w[open resolved].include?(status)

          entries, next_cursor = Reports::Queue.page(kind: kind, status: status, cursor: params[:cursor], limit: limit_param)
          present = kind == "name" ? ReviewEntryPresenter.method(:name) : ReviewEntryPresenter.method(:sentence)
          render json: { entries: entries.map { |e| present.call(e) }, next_cursor: next_cursor }
        end

        private

        def limit_param
          return 25 unless params.key?(:limit)

          value = Integer(params[:limit].to_s, 10, exception: false)
          raise AppError.validation({ limit: [ I18n.t("errors.messages.invalid") ] }) unless value&.between?(1, 100)

          value
        end
      end
    end
  end
end
