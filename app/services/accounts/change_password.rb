module Accounts
  # PATCH /me/password: current password required; every OTHER token of the user is revoked (docs/api-contract.md endpoint 38).
  class ChangePassword
    def self.call(...) = new.call(...)

    def call(user:, current_password:, new_password:, keep_token: nil, at: Time.current)
      identity = user.identity
      raise AppError.new("forbidden") unless user.registered? && identity

      unless current_password.to_s.bytesize <= Identity::PASSWORD_MAX_BYTES && identity.authenticate(current_password.to_s)
        raise AppError.validation({ current_password: [ I18n.t("errors.password.wrong") ] }, codes: { current_password: [ "wrong" ] })
      end

      identity.password = new_password.to_s
      raise AppError.from_record(identity) unless identity.save

      revoked = user.auth_tokens.where(revoked_at: nil)
      revoked = revoked.where.not(id: keep_token.id) if keep_token
      revoked.update_all(revoked_at: at)
      true
    end
  end
end
