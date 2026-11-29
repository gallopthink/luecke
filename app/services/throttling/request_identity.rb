require "ipaddr"

module Throttling
  # Who is behind a request, as far as the rate limiter may trust (docs/02-architecture.md 13.6):
  #  * the client IP comes from CLIENT_IP_HEADER only when TRUSTED_PROXY=1 (the app must then be reachable only
  #    through the platform proxy), otherwise from Rails' remote_ip;
  #  * a token counts as an identity only AFTER it validated against auth_tokens, so random bearer strings cannot
  #    mint unlimited buckets: such requests fall back to the IP bucket.
  class RequestIdentity
    Result = Data.define(:ip, :user_id, :token_digest) do
      def authenticated? = !user_id.nil?
      def general_key = authenticated? ? "t:#{token_digest.first(24)}" : "ip:#{ip}"
    end

    ENV_KEY = "lucke.throttle_identity".freeze
    MAX_BODY = 16.kilobytes

    class << self
      # `rack_request` is a Rack::Attack::Request. The result is memoized per request.
      def for(rack_request)
        rack_request.env[ENV_KEY] ||= build(rack_request)
      end

      # Normalised login/reset email from a JSON body or a form, nil when absent. Never raises.
      def email_param(rack_request)
        raw = json_request?(rack_request) ? json_body(rack_request)["email"] : rack_request.params["email"]
        value = Identity.normalize_email(raw)
        value.presence&.first(254)
      rescue StandardError
        nil
      end

      private

      def build(req)
        user_id, digest = validated_token(req)
        Result.new(ip: client_ip(req), user_id: user_id, token_digest: digest)
      end

      def client_ip(req)
        header = Rails.configuration.x.client_ip_header
        if Rails.configuration.x.trusted_proxy && header.present?
          candidate = req.get_header("HTTP_#{header.upcase.tr('-', '_')}").to_s.split(",").first.to_s.strip
          return candidate if valid_ip?(candidate)
        end
        ActionDispatch::Request.new(req.env).remote_ip.to_s
      end

      def valid_ip?(candidate)
        candidate.present? && IPAddr.new(candidate) && true
      rescue IPAddr::Error
        false
      end

      # Same precedence as Authentication::Resolver: bearer first (no fallback), else the signed cookie.
      def validated_token(req)
        raw = Authentication::Resolver.bearer_from_header(req.get_header("HTTP_AUTHORIZATION"))
        raw ||= ActionDispatch::Request.new(req.env).cookie_jar.signed[Identified::COOKIE]
        return [ nil, nil ] unless raw.is_a?(String)

        token = AuthToken.find_active_by_raw(raw)
        token ? [ token.user_id, token.token_digest ] : [ nil, nil ]
      rescue StandardError
        [ nil, nil ]
      end

      def json_request?(req) = req.media_type.to_s.include?("json")

      def json_body(req)
        return {} if req.content_length.to_i > MAX_BODY

        body = req.body.read(MAX_BODY + 1).to_s
        req.body.rewind
        parsed = JSON.parse(body)
        parsed.is_a?(Hash) ? parsed : {}
      rescue JSON::ParserError
        {}
      end
    end
  end
end
