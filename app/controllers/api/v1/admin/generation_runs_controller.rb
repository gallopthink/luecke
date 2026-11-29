module Api
  module V1
    module Admin
      class GenerationRunsController < Api::V1::BaseController
        before_action :require_admin!

        def index
          runs, next_cursor = Content::RunsPage.call(cursor: params[:cursor], limit: limit_param)
          render json: { runs: runs.map { |r| GenerationRunPresenter.call(r) }, next_cursor: next_cursor }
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
