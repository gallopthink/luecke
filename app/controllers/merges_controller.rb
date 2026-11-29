# Confirmation step after a login where guest AND account both have progress ("142 + 560 = 702 Punkte").
class MergesController < ApplicationController
  before_action :require_registered!
  before_action :load_pending_guest

  def show; end

  def create
    clear_pending_merge_cookie
    if params[:confirm] == "1" && @guest
      summary = Accounts::MergeGuest.call(guest: @guest, account: current_user)
      flash[:notice] = t("ui.merges.merged", points: summary.points)
    else
      flash[:notice] = t("ui.merges.declined")
    end
    redirect_to root_path, status: :see_other
  end

  private

  # The pending cookie may be gone (30 minutes) or the merge already done: then there is nothing to confirm.
  def load_pending_guest
    token = AuthToken.find_active_by_raw(pending_merge_token)
    guest = token&.user
    @guest = guest if guest&.guest? && guest.merged_into_id.nil?
    return if @guest || action_name == "create"

    redirect_to root_path
  end
end
