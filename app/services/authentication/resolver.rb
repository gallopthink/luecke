module Authentication
  # Resolves the acting user from the raw credentials of a request (docs/02-architecture.md ADR-4).
  #
  #   bearer first, then the signed cookie token. A presented-but-unknown/expired/revoked token is reported as
  #   `error: :invalid_token` (the caller decides: protected endpoints answer 401, public ones treat it as anonymous).
  #   No credentials at all is simply anonymous (`user` nil, `error` nil).
  class Resolver
    Result = Data.define(:user, :token, :source, :error) do
      def authenticated? = !user.nil?
      def anonymous? = user.nil? && error.nil?
      def invalid? = !error.nil?
    end

    SLIDE_INTERVAL = 1.day

    def self.call(...) = new.call(...)

    # `bearer` and `cookie` are raw token strings (or nil).
    def call(bearer: nil, cookie: nil, at: Time.current)
      if bearer.present?
        lookup(bearer, :bearer, at)
      elsif cookie.present?
        lookup(cookie, :cookie, at)
      else
        Result.new(user: nil, token: nil, source: nil, error: nil)
      end
    end

    # "Bearer lk_..." -> "lk_..."; any other scheme is ignored (anonymous).
    def self.bearer_from_header(header)
      scheme, value = header.to_s.split(" ", 2)
      return nil unless scheme&.casecmp?("bearer")

      value&.strip.presence
    end

    private

    def lookup(raw, source, at)
      token = AuthToken.find_active_by_raw(raw)
      user = token&.user
      return Result.new(user: nil, token: nil, source: source, error: :invalid_token) if user.nil? || user.merged_into_id

      slide!(token, at)
      user.touch_last_seen!(at)
      Result.new(user: user, token: token, source: source, error: nil)
    end

    # Sliding expiry, written at most once per day (docs/02-architecture.md section 5.2 auth_tokens).
    def slide!(token, at)
      return if token.last_used_at && token.last_used_at > at - SLIDE_INTERVAL

      ttl = token.purpose_guest? ? AuthToken::GUEST_TTL : AuthToken::SESSION_TTL
      token.update_columns(last_used_at: at, expires_at: at + ttl)
    end
  end
end
