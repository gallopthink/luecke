class GroupMembersController < ApplicationController
  before_action :require_user!

  # Owner removes a member; the owner's manage view confirms by name.
  def destroy
    name = User.find_by(public_id: params[:user].to_s)&.display_name
    Groups::Kick.call(owner: current_user, group: params[:id], member_public_id: params[:user])
    flash[:group_status] = "removed"
    flash[:removed_name] = name
    redirect_to group_path(params[:id], ansicht: "verwalten"), status: :see_other
  end
end
