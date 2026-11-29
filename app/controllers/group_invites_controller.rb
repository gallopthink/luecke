class GroupInvitesController < ApplicationController
  before_action :require_user!, only: :rotate

  # Public landing for an invite link: group name and member count only (no member data). Creates no identity.
  def show
    code = params[:code].to_s
    preview = Groups::Preview.call(code: code)
    @screen = Ui::GroupsScreen.new(mode: :invite, group: preview, invite_code: code, needs_name: current_user.nil? || current_user.display_name.blank?,
                                   name_value: flash[:name_value].to_s, name_error: flash[:name_error])
  rescue AppError => e
    raise unless e.code == "invalid_invite_code"

    @screen = Ui::GroupsScreen.new(mode: :invite_invalid)
    render :show, status: :not_found
  end

  def rotate
    Groups::RotateInvite.call(owner: current_user, group: params[:id])
    flash[:group_status] = "new_code"
    redirect_to group_path(params[:id], ansicht: "verwalten"), status: :see_other
  end
end
