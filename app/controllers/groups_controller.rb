# Freunde-Gruppen: my groups + create/join forms (index), group board / invite code / manage view (show).
class GroupsController < ApplicationController
  before_action :require_user!

  PERIODS = { "woche" => "week", "gesamt" => "all" }.freeze

  def index
    @screen = index_screen
  end

  def create
    return redirect_to(groups_path, status: :see_other) if current_user.display_name.blank?

    group = Groups::Create.call(user: current_user, name: params[:name].to_s)
    redirect_to group_path(group.public_id, ansicht: "neu"), status: :see_other
  rescue AppError => e
    raise unless e.code == "validation_failed"

    @screen = index_screen(create_value: params[:name].to_s, create_error: error_messages(e).first)
    render :index, status: :unprocessable_entity
  end

  def show
    group = Groups::Access.find_for_member!(current_user, params[:id])
    info = GroupPresenter.call(group, current_user, base_url: request.base_url)
    owner = info[:role] == "owner"
    @screen =
      if owner && params[:ansicht] == "verwalten" then manage_screen(group, info)
      elsif owner && params[:ansicht] == "neu" then Ui::GroupsScreen.new(mode: :created, group: info, guest: current_user.guest?)
      else board_screen(group, info)
      end
  end

  private

  def index_screen(**overrides)
    Ui::GroupsScreen.new(mode: :index, groups: GroupPresenter.list(current_user, base_url: request.base_url), needs_name: current_user.display_name.blank?,
                         name_value: flash[:name_value].to_s, name_error: flash[:name_error], **overrides)
  end

  def board_screen(group, info)
    period = PERIODS.fetch(params[:zeitraum].to_s, "week")
    board = Leaderboards::Query.call(user: current_user, scope: "group", group: group, period: period)
    Ui::GroupsScreen.new(mode: :board, group: info, board: board.to_h, period: period)
  end

  def manage_screen(group, info)
    members = GroupMembership.where(friend_group_id: group.id).includes(:user).order(:joined_at, :id).map do |m|
      { user_id: m.user.public_id, name: m.user.display_name.presence || t("ui.groups.unnamed"), role: m.role }
    end
    Ui::GroupsScreen.new(mode: :manage, group: info, members: members, flash_status: flash[:group_status]&.to_sym, removed_name: flash[:removed_name])
  end
end
