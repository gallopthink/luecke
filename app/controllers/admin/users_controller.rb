module Admin
  # Rename or lock a reported display name (HTML twin of PATCH /admin/users/{id}). The checkbox state is authoritative here.
  class UsersController < ApplicationController
    before_action :require_admin!

    def update
      user = ::User.find_by(public_id: params[:id].to_s, merged_into_id: nil) or raise AppError.new("not_found")
      name = params.key?(:display_name) && params[:display_name].present? ? params[:display_name] : :keep
      ::Admin::Users.update(admin: current_user, user: user, display_name: name, name_locked: params[:name_locked] == "1")
      redirect_to admin_reports_path(art: "name"), status: :see_other, notice: t("ui.admin.name_updated")
    rescue AppError => e
      raise unless e.code == "validation_failed"

      redirect_to admin_reports_path(art: "name"), status: :see_other, alert: error_messages(e).first
    end
  end
end
