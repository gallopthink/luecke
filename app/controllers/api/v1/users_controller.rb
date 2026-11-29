module Api
  module V1
    # POST /users/{user_id}/report (name reports); the admin counterpart lives in Admin::UsersController.
    class UsersController < BaseController
      def report
        result = Reports::CreateNameReport.call(user: current_user, target_public_id: params[:user_id], category: params[:category].to_s, note: params[:note])
        render json: { message: I18n.t("api.messages.report_name") }, status: result.created? ? :created : :ok
      end
    end
  end
end
