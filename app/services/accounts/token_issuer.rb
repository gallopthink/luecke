module Accounts
  # Creates opaque bearer tokens (`lk_` + 32 random bytes, URL-safe base64). Only SHA-256 digests are stored.
  class TokenIssuer
    Issued = Data.define(:raw, :record) do
      def expires_at = record.expires_at
    end

    def self.issue(...) = new.issue(...)

    def issue(user, purpose:, client: "api", user_agent: nil, at: Time.current)
      raw = "#{AuthToken::RAW_PREFIX}#{SecureRandom.urlsafe_base64(32)}"
      ttl = purpose.to_s == "guest" ? AuthToken::GUEST_TTL : AuthToken::SESSION_TTL
      record = AuthToken.create!(
        user: user, token_digest: AuthToken.digest(raw), purpose: purpose.to_s, client: client,
        user_agent: user_agent.to_s.slice(0, 255).presence, last_used_at: at, expires_at: at + ttl
      )
      Issued.new(raw: raw, record: record)
    end
  end
end
