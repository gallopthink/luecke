module Accounts
  # Sign-up (docs/api-contract.md endpoint 4, ADR-4). A guest caller is PROMOTED IN PLACE: same users row, so every
  # attempt, point and mastery stays and "totals equal P" holds by construction (AC-41). The guest token is revoked
  # and a session token issued. An anonymous caller gets a fresh registered user.
  class Signup
    Result = Data.define(:user, :issued, :promoted)

    EMAIL_MAX = 254

    def self.call(...) = new.call(...)

    def call(email:, password:, display_name: nil, current_user: nil, client: "api", user_agent: nil, at: Time.current)
      raise AppError.new("already_registered") if current_user&.registered?

      email_n = Identity.normalize_email(email)
      name = validate!(email_n, password.to_s, display_name, current_user)

      User.transaction do
        user, promoted = prepare_user(current_user, at)
        create_identity!(user, email_n, email.to_s.strip, password.to_s)
        apply_display_name!(user, name)
        revoke_tokens!(user, at) if promoted
        Result.new(user: user, issued: TokenIssuer.issue(user, purpose: "session", client: client, user_agent: user_agent, at: at), promoted: promoted)
      end
    rescue ActiveRecord::RecordNotUnique
      # Lost a race on the unique identity (or name): same generic answers as the pre-checks.
      raise taken_error
    end

    private

    def validate!(email_n, password, display_name, current_user)
      fields = {}
      fields[:email] = [ I18n.t("errors.email.invalid_or_taken") ] unless email_acceptable?(email_n)
      password_errors = password_errors_for(password)
      fields[:password] = password_errors if password_errors.any?
      name = nil
      codes = {}
      if display_name.present?
        name = DisplayName.check(display_name, user: current_user)
        unless name.valid?
          fields[:display_name] = name.codes.map { |c| I18n.t("errors.display_name.#{c}") }
          codes[:display_name] = name.codes
        end
      end
      raise AppError.validation(fields, codes: codes) if fields.any?

      name
    end

    # Invalid format and "already taken" deliberately share one message (AC-43, no account enumeration).
    def email_acceptable?(email_n)
      email_n.length <= EMAIL_MAX && email_n.match?(Identity::EMAIL_FORMAT) && !Identity.exists?(provider: "password", uid: email_n)
    end

    def password_errors_for(password)
      bytes = password.bytesize
      return [ I18n.t("errors.password.too_short", count: Identity::PASSWORD_MIN_BYTES) ] if bytes < Identity::PASSWORD_MIN_BYTES
      return [ I18n.t("errors.password.too_long", count: Identity::PASSWORD_MAX_BYTES) ] if bytes > Identity::PASSWORD_MAX_BYTES

      []
    end

    def prepare_user(current_user, at)
      if current_user&.guest?
        user = current_user.tap(&:lock!)
        user.update!(kind: "registered", registered_at: at)
        [ user, true ]
      else
        [ User.create!(kind: "registered", registered_at: at, last_seen_at: at), false ]
      end
    end

    def create_identity!(user, email_n, email_as_typed, password)
      Identity.create!(user: user, provider: "password", uid: email_n, email: email_as_typed.presence || email_n, password: password, last_login_at: Time.current)
    rescue ActiveRecord::RecordInvalid
      raise taken_error
    end

    def apply_display_name!(user, checked)
      return unless checked

      user.update!(display_name: checked.name, display_name_key: checked.key)
    end

    def revoke_tokens!(user, at)
      user.auth_tokens.where(revoked_at: nil).update_all(revoked_at: at)
    end

    def taken_error
      AppError.validation({ email: [ I18n.t("errors.email.invalid_or_taken") ] })
    end
  end
end
