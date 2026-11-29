# Resolves "who is acting" for HTML and API controllers through Authentication::Resolver (docs/02-architecture.md ADR-4).
# Named `Identified` (not `Authentication`) because `Authentication::` is the services namespace.
module Identified
  extend ActiveSupport::Concern

  COOKIE = :lucke_token
  PENDING_MERGE_COOKIE = :lucke_pending_merge
  COOKIE_TTL = 400.days
  PENDING_MERGE_TTL = 30.minutes

  included do
    before_action :resolve_identity
    helper_method :current_user, :signed_in? if respond_to?(:helper_method)
  end

  def current_user = Current.user
  def signed_in? = current_user.present?

  # Lograge picks this up: public user id only, never email or token.
  def append_info_to_payload(payload)
    super
    payload[:user_id] = Current.user&.public_id
  end

  private

  # HTML controllers authenticate with the cookie only (no ambient Authorization header); API controllers add the bearer.
  def accepts_bearer? = false

  def bearer_token
    accepts_bearer? ? Authentication::Resolver.bearer_from_header(request.authorization) : nil
  end

  def cookie_token
    value = cookies.signed[COOKIE]
    value.is_a?(String) ? value : nil
  end

  def resolve_identity
    result = Authentication::Resolver.call(bearer: bearer_token, cookie: cookie_token)
    Current.user = result.user
    Current.auth_token = result.token
    Current.auth_source = result.source
    Current.auth_error = result.error
    cookies.delete(COOKIE) if result.invalid? && result.source == :cookie && cookie_writable?
  end

  # API controllers never write cookies; the web UI owns them.
  def cookie_writable? = true

  def web_cookie_options(expires)
    { expires: expires, httponly: true, same_site: :lax, secure: Rails.env.production? }
  end

  def write_identity_cookie(raw_token)
    cookies.signed[COOKIE] = web_cookie_options(COOKIE_TTL.from_now).merge(value: raw_token)
  end

  def clear_identity_cookie
    cookies.delete(COOKIE)
  end

  def write_pending_merge_cookie(raw_guest_token)
    cookies.signed[PENDING_MERGE_COOKIE] = web_cookie_options(PENDING_MERGE_TTL.from_now).merge(value: raw_guest_token)
  end

  def pending_merge_token
    value = cookies.signed[PENDING_MERGE_COOKIE]
    value.is_a?(String) ? value : nil
  end

  def clear_pending_merge_cookie
    cookies.delete(PENDING_MERGE_COOKIE)
  end
end
