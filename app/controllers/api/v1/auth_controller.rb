module Api
  module V1
    # /api/v1/auth/*: guest bootstrap, sign-up (promotes the guest), login (+merge rules), logout, merge, password reset.
    # Credentials that are present but invalid are treated as "anonymous" on the public endpoints below.
    class AuthController < BaseController
      PUBLIC = %i[guest signup login password_reset password_reset_confirm].freeze
      skip_before_action :authenticate_user!, only: PUBLIC
      before_action :require_registered!, only: :merge

      # Idempotent: a valid identity is echoed back with its own token; otherwise a guest is created.
      def guest
        if current_user
          token = Current.auth_token
          return render json: AuthResultPresenter.call(user: current_user, raw_token: raw_credential_token, expires_at: token.expires_at)
        end

        result = Accounts::GuestBootstrap.call(client: "api", user_agent: request.user_agent)
        render json: AuthResultPresenter.call(user: result.user, raw_token: result.issued.raw, expires_at: result.issued.expires_at),
               status: :created
      end

      def signup
        result = Accounts::Signup.call(
          email: params[:email].to_s, password: params[:password].to_s, display_name: params[:display_name].presence,
          current_user: current_user, client: "api", user_agent: request.user_agent
        )
        render json: AuthResultPresenter.call(user: result.user, raw_token: result.issued.raw, expires_at: result.issued.expires_at),
               status: :created
      end

      def login
        result = Accounts::Login.call(
          email: params[:email].to_s, password: params[:password].to_s, merge: merge_param, current_user: current_user,
          client: "api", user_agent: request.user_agent
        )
        render json: AuthResultPresenter.call(user: result.user, raw_token: result.issued.raw, expires_at: result.issued.expires_at,
                                              merged: result.merged, merge_pending: result.merge_pending)
      end

      def logout
        Accounts::Logout.call(token: Current.auth_token)
        head :no_content
      end

      # Bearer = the ACCOUNT; `guest_token` proves ownership of the guest identity. confirm:false declines.
      def merge
        guest = AuthToken.find_active_by_raw(required_string(:guest_token))&.user
        raise AppError.validation({ guest_token: [ I18n.t("errors.merge.not_mergeable") ] }) unless guest

        summary = if params.fetch(:confirm, true) == false
                    Accounts::MergeGuest::Summary.nothing
        else
                    Accounts::MergeGuest.call(guest: guest, account: current_user)
        end
        render json: { user: UserPresenter.call(current_user.reload), merge: summary.to_h }
      end

      def password_reset
        Accounts::PasswordReset.request(email: required_string(:email))
        head :accepted
      end

      def password_reset_confirm
        Accounts::PasswordReset.confirm(token: required_string(:token), password: params[:password].to_s)
        head :no_content
      end

      private

      # Tri-state: absent/null = ask only if needed; true = merge now; false = log in without merging.
      def merge_param
        return nil unless params.key?(:merge)

        value = params[:merge]
        return value if [ true, false, nil ].include?(value)

        raise AppError.validation({ merge: [ I18n.t("errors.messages.invalid") ] })
      end
    end
  end
end
