class RegistrationsController < ApplicationController
  before_action :redirect_registered, only: %i[new create]

  def new
    @errors = []
  end

  def create
    result = Accounts::Signup.call(
      email: params[:email], password: params[:password], display_name: params[:display_name].presence,
      current_user: current_user, client: "web", user_agent: request.user_agent
    )
    write_identity_cookie(result.issued.raw)
    redirect_to root_path, status: :see_other, notice: t("ui.registrations.created")
  rescue AppError => e
    raise unless e.code == "validation_failed"

    @errors = error_messages(e)
    render :new, status: :unprocessable_entity
  end

  private

  def redirect_registered
    redirect_to account_path if current_user&.registered?
  end
end
