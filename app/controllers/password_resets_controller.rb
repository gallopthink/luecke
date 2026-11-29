class PasswordResetsController < ApplicationController
  def new; end

  # Always the same answer, whether or not the email exists.
  def create
    Accounts::PasswordReset.request(email: params[:email])
    redirect_to login_path, status: :see_other, notice: t("ui.password_resets.requested")
  end

  def edit
    @token = params[:token]
    @errors = []
    render :invalid_link, status: :unprocessable_entity unless Accounts::PasswordReset.valid_token?(@token)
  end

  def update
    Accounts::PasswordReset.confirm(token: params[:token], password: params[:password])
    redirect_to login_path, status: :see_other, notice: t("ui.password_resets.changed")
  rescue AppError => e
    raise unless e.code == "validation_failed"

    @token = params[:token]
    @errors = error_messages(e)
    render :edit, status: :unprocessable_entity
  end
end
