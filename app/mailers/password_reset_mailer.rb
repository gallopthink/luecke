class PasswordResetMailer < ApplicationMailer
  # Called as PasswordResetMailer.with(identity: identity).reset. The token is minted here, at delivery time,
  # so it never sits in the job queue's arguments.
  def reset
    @identity = params.fetch(:identity)
    @token = @identity.generate_token_for(:password_reset)
    @url = edit_password_reset_url(token: @token)
    mail(to: @identity.email, subject: t(".subject"))
  end
end
