module Api
  module V1
    module Admin
      class UsersController < Api::V1::BaseController
        before_action :require_admin!

        def update
          user = ::User.find_by(public_id: params[:user_id].to_s, merged_into_id: nil) or raise AppError.new("not_found")
          raise AppError.validation({ base: [ I18n.t("errors.messages.blank") ] }) unless params.key?(:display_name) || params.key?(:name_locked)

          locked = params[:name_locked]
          raise AppError.validation({ name_locked: [ I18n.t("errors.messages.invalid") ] }) unless [ true, false, nil ].include?(locked)

          name = params.key?(:display_name) ? params[:display_name] : :keep
          raise AppError.validation({ display_name: [ I18n.t("errors.messages.invalid") ] }) unless name == :keep || name.nil? || name.is_a?(String)

          ::Admin::Users.update(admin: current_user, user: user, display_name: name, name_locked: locked)
          render json: { user: UserPresenter.call(user.reload) }
        end
      end
    end
  end
end
