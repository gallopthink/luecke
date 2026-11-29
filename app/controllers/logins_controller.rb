class LoginsController < ApplicationController
  def new
    @errors = []
  end

  # Applies the merge rules of docs/api-contract.md 2.7. With progress on both sides nothing moves: the guest token
  # is parked in the signed 30-minute `lucke_pending_merge` cookie and the confirmation screen decides.
  def create
    guest_raw = current_user&.guest? ? cookie_token : nil
    result = Accounts::Login.call(email: params[:email], password: params[:password], current_user: current_user,
                                  client: "web", user_agent: request.user_agent)
    write_identity_cookie(result.issued.raw)
    if result.merge_pending
      write_pending_merge_cookie(guest_raw)
      redirect_to account_merge_path, status: :see_other
    else
      redirect_to root_path, status: :see_other, notice: t("ui.logins.signed_in")
    end
  rescue AppError => e
    raise unless %w[invalid_credentials validation_failed].include?(e.code)

    @errors = [ t("ui.logins.invalid") ]
    render :new, status: :unprocessable_entity
  end

  def destroy
    Accounts::Logout.call(token: Current.auth_token)
    clear_identity_cookie
    clear_pending_merge_cookie
    redirect_to root_path, status: :see_other, notice: t("ui.logins.signed_out")
  end
end
