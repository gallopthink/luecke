module Api
  module V1
    class LeaderboardsController < BaseController
      def show
        board = Leaderboards::Query.call(user: current_user, scope: params[:scope].presence || "global", period: params[:period].presence || "week",
                                         topic: params[:topic], group: params[:group_id], limit: limit_param)
        render json: board.to_h
      end

      private

      def limit_param
        return nil unless params.key?(:limit)

        value = Integer(params[:limit].to_s, 10, exception: false)
        raise AppError.validation({ limit: [ I18n.t("errors.messages.invalid") ] }, codes: { limit: [ "invalid" ] }) unless value&.between?(1, 100)

        value
      end
    end
  end
end
