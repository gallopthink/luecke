class GroupMembershipsController < ApplicationController
  before_action :require_user!

  # Join by code (form field `code`). An invalid code changes nothing and shows the German error (AC-53).
  def create
    return redirect_to(groups_path, status: :see_other) if current_user.display_name.blank?

    group = Groups::Join.call(user: current_user, code: params[:code].to_s)
    redirect_to group_path(group.public_id), status: :see_other
  rescue AppError => e
    raise unless e.code == "invalid_invite_code"

    @screen = Ui::GroupsScreen.new(mode: :index, groups: GroupPresenter.list(current_user, base_url: request.base_url), join_value: params[:code].to_s,
                                   join_error: e.message)
    render "groups/index", status: :unprocessable_entity
  end

  def destroy
    Groups::Leave.call(user: current_user, group: params[:id])
    redirect_to groups_path, status: :see_other
  end
end
