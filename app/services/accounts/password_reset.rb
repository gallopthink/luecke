module Accounts
  # Forgot/reset password (docs/api-contract.md endpoints 8/9). Stateless 1-hour token (`generates_token_for`),
  # invalidated by the password change itself (single use). `request` never reveals whether the email exists.
  class PasswordReset
    def self.request(email:)
      identity = Identity.find_by_email(email)
      PasswordResetMailer.with(identity: identity).reset.deliver_later if identity
      nil
    end

    def self.confirm(token:, password:, at: Time.current)
      identity = Identity.find_by_token_for(:password_reset, token.to_s)
      raise AppError.validation({ token: [ I18n.t("errors.token.invalid") ] }, codes: { token: [ "invalid" ] }) unless identity

      identity.password = password.to_s
      raise AppError.from_record(identity) unless identity.save

      identity.user.auth_tokens.where(revoked_at: nil).update_all(revoked_at: at)
      identity.user
    end

    # For the HTML form: is this link still good?
    def self.valid_token?(token)
      Identity.find_by_token_for(:password_reset, token.to_s).present?
    end
  end
end
