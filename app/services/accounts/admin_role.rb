module Accounts
  # The ONLY way to become (or stop being) an admin: `bin/rails admin:grant EMAIL=... CONFIRM=1` / `admin:revoke`.
  # No env-based auto-grant, no endpoint (docs/08-design-gate-decisions.md, ADR 7.1 "Admin").
  class AdminRole
    class Error < StandardError; end

    def self.find_registered!(email)
      identity = Identity.find_by_email(email)
      raise Error, "Kein Konto mit dieser E-Mail-Adresse gefunden." unless identity
      raise Error, "Nur registrierte Konten können Admin sein." unless identity.user.registered?

      identity.user
    end

    def self.grant!(email)
      user = find_registered!(email)
      user.update!(role: "admin")
      user
    end

    def self.revoke!(email)
      user = find_registered!(email)
      user.update!(role: "user")
      user
    end
  end
end
