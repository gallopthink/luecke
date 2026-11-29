module Api
  module V1
    class MeController < BaseController
      before_action :require_registered!, only: :password

      def show
        render json: { user: UserPresenter.call(current_user) }
      end

      def update
        Accounts::DisplayName.set(current_user, required_string(:display_name))
        render json: { user: UserPresenter.call(current_user.reload) }
      end

      # Re-authenticated erasure: password for registered users, `X-Confirm-Delete: true` for guests.
      def destroy
        Accounts::Erase.call(user: current_user, password: params[:password], confirmed: request.headers["X-Confirm-Delete"] == "true")
        head :no_content
      end

      def password
        Accounts::ChangePassword.call(user: current_user, current_password: params[:current_password].to_s,
                                      new_password: params[:new_password].to_s, keep_token: Current.auth_token)
        head :no_content
      end

      def progress
        render json: Learning::ProgressSummary.call(current_user)
      end

      def mastery
        render json: Learning::MasteryMap.call(current_user)
      end
    end
  end
end
