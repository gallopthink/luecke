# Throttles of docs/api-contract.md 0.3 (rev 2). Counters live in the in-process cache (single machine in v1).
# Keys never use the email alone (no lock-out DoS) and never use unvalidated tokens.
# RACK_ATTACK_ENABLED=0 switches everything off (local experiments only).
class Rack::Attack
  Rack::Attack.enabled = ENV.fetch("RACK_ATTACK_ENABLED", "1") != "0"
  Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new(size: 16 * 1024 * 1024) if Rails.env.test?

  # ---- request classifiers ------------------------------------------------------------------------------
  # Each pairs the JSON API path with its HTML twin (docs/api-contract.md section 1).
  CLASSIFIERS = {
    guest_creation: [ nil, %r{\A/(?:api/v1/auth/guest|runden|konto/name)\z} ],
    signup: [ "POST", %r{\A/(?:api/v1/auth/signup|registrieren)\z} ],
    login: [ "POST", %r{\A/(?:api/v1/auth/login|anmelden)\z} ],
    reset_request: [ "POST", %r{\A/(?:api/v1/auth/password_reset|passwort/vergessen)\z} ],
    reset_confirm: [ nil, %r{\A/(?:api/v1/auth/password_reset/confirm|passwort/zuruecksetzen)\z} ],
    answer: [ "POST", %r{\A/(?:api/v1/items/[^/]+/answer|runden/[^/]+/antworten)\z} ],
    report: [ "POST", %r{\A/(?:api/v1/items/[^/]+/report|fehler-meldungen)\z} ],
    create_group: [ "POST", %r{\A/(?:api/v1/groups|gruppen)\z} ],
    group_preview: [ "GET", %r{\A/(?:api/v1/groups/preview|g/[^/]+)\z} ],
    join_group: [ "POST", %r{\A/(?:api/v1/groups/join|gruppen/beitreten)\z} ],
    display_name: [ "PATCH", %r{\A/(?:api/v1/me|konto/name)\z} ],
    name_report: [ "POST", %r{\A/api/v1/users/[^/]+/report\z} ],
    group_tools: [ nil, %r{\A/(?:api/v1/groups/[^/]+/(?:members/[^/]+|invite/rotate)|gruppen/[^/]+/(?:mitglieder/[^/]+|einladung))\z} ],
    password_check: [ nil, %r{\A/(?:api/v1/me(?:/password)?|konto(?:/passwort)?)\z} ]
  }.freeze

  # Resolved lazily at request time (app constants must not be loaded while initializers run).
  def self.identity = ::Throttling::RequestIdentity

  def self.match?(req, name)
    verb, pattern = CLASSIFIERS.fetch(name)
    return false unless pattern.match?(req.path)

    verb ? req.request_method == verb : (req.request_method != "GET" && req.request_method != "HEAD")
  end

  def self.password_check?(req)
    match?(req, :password_check) && (req.delete? || req.path.end_with?("/password", "/passwort"))
  end

  def self.api?(req) = req.path == "/api/v1" || req.path.start_with?("/api/v1/")

  # ---- throttles ------------------------------------------------------------------------------------------
  throttle("api/general", limit: 300, period: 5.minutes) { |req| identity.for(req).general_key if api?(req) }

  # Guest bootstrap: only requests that would CREATE a guest (no valid identity) count.
  throttle("guests/ip", limit: 120, period: 1.hour) do |req|
    id = identity.for(req)
    id.ip if match?(req, :guest_creation) && !id.authenticated?
  end

  # Global guest-creation ceiling is ALERT-ONLY: it logs and raises an admin flag, it never answers 429.
  track("guests/global-ceiling", limit: ->(_req) { ENV.fetch("GUEST_CEILING_PER_HOUR", 5000).to_i }, period: 1.hour) do |req|
    "all" if match?(req, :guest_creation) && !identity.for(req).authenticated?
  end

  throttle("signup/ip", limit: 10, period: 1.hour) { |req| identity.for(req).ip if match?(req, :signup) }

  throttle("login/ip+email/minute", limit: 5, period: 1.minute) do |req|
    "#{identity.for(req).ip}|#{identity.email_param(req)}" if match?(req, :login)
  end
  throttle("login/ip+email/hour", limit: 20, period: 1.hour) do |req|
    "#{identity.for(req).ip}|#{identity.email_param(req)}" if match?(req, :login)
  end
  throttle("login/ip/minute", limit: 30, period: 1.minute) { |req| identity.for(req).ip if match?(req, :login) }

  throttle("password_reset/ip+email/hour", limit: 3, period: 1.hour) do |req|
    "#{identity.for(req).ip}|#{identity.email_param(req)}" if match?(req, :reset_request)
  end
  throttle("password_reset/ip/hour", limit: 10, period: 1.hour) { |req| identity.for(req).ip if match?(req, :reset_request) }
  throttle("password_reset_confirm/ip/hour", limit: 20, period: 1.hour) { |req| identity.for(req).ip if match?(req, :reset_confirm) }

  # ---- per-user limits (validated tokens only; anonymous requests are not counted here) ----------------------
  def self.user_throttle(name, limit:, period:, classifier:)
    throttle(name, limit: limit, period: period) do |req|
      id = identity.for(req)
      "u:#{id.user_id}" if id.authenticated? && match?(req, classifier)
    end
  end

  user_throttle "answer/user", limit: 120, period: 1.minute, classifier: :answer
  user_throttle "report/user", limit: 20, period: 1.hour, classifier: :report
  user_throttle "groups/create/user", limit: 10, period: 1.day, classifier: :create_group
  user_throttle "groups/join/user", limit: 10, period: 10.minutes, classifier: :join_group
  user_throttle "display_name/user", limit: 10, period: 1.day, classifier: :display_name
  user_throttle "name_report/user", limit: 10, period: 1.day, classifier: :name_report
  user_throttle "group_tools/user", limit: 30, period: 1.hour, classifier: :group_tools

  throttle("groups/join/ip", limit: 30, period: 10.minutes) { |req| identity.for(req).ip if match?(req, :join_group) }
  # Invite landing / preview: also an invite-code oracle, so it gets its own per-IP bound.
  throttle("groups/preview/ip", limit: 60, period: 10.minutes) { |req| identity.for(req).ip if match?(req, :group_preview) }

  # Re-authentication endpoints (change password, delete account): bounds password guessing by a hijacked session.
  throttle("password_check/user", limit: 10, period: 1.hour) do |req|
    id = identity.for(req)
    "u:#{id.user_id}" if id.authenticated? && password_check?(req)
  end

  # ---- responses and alerts ----------------------------------------------------------------------------------
  self.throttled_responder = lambda do |request|
    match = request.env["rack.attack.match_data"]
    retry_after = [ (match[:period] - (match[:epoch_time] % match[:period])).to_i, 1 ].max
    message = I18n.t("errors.api.rate_limited")
    if api?(request)
      body = { error: { code: "rate_limited", message: message, details: { retry_after: retry_after },
                        request_id: request.env["action_dispatch.request_id"] }.compact }
      [ 429, { "content-type" => "application/json; charset=utf-8", "retry-after" => retry_after.to_s, "cache-control" => "no-store" }, [ body.to_json ] ]
    else
      [ 429, { "content-type" => "text/plain; charset=utf-8", "retry-after" => retry_after.to_s }, [ message ] ]
    end
  end

  ActiveSupport::Notifications.subscribe("track.rack_attack") do |_name, _start, _finish, _id, payload|
    next unless payload[:request].env["rack.attack.matched"] == "guests/global-ceiling"

    Rails.logger.warn("[alert] guest creation ceiling exceeded (#{ENV.fetch('GUEST_CEILING_PER_HOUR', 5000)}/hour); requests are NOT blocked")
    Rails.cache.write("alert:guest_ceiling", Time.current.iso8601, expires_in: 1.hour)
  end
end

Rails.application.config.after_initialize do
  if Rails.env.production? && !(Rails.configuration.x.trusted_proxy && Rails.configuration.x.client_ip_header)
    Rails.logger.warn("[rack-attack] CLIENT_IP_HEADER/TRUSTED_PROXY=1 not set: client IPs come from Rails' remote_ip, which trusts " \
                      "X-Forwarded-For from private proxies. Set both on Fly/Render (docs/02-architecture.md 13.6).")
  end
end
