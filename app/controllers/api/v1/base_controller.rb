module Api
  module V1
    # Base of every /api/v1 controller (docs/api-contract.md section 0):
    # JSON only, error envelope, bearer-or-cookie identity, CSRF header for cookie callers, no-store caching.
    class BaseController < ActionController::API
      include ActionController::Cookies
      include ActionController::RequestForgeryProtection
      include Identified
      include Authorization

      MAX_BODY_BYTES = 16.kilobytes
      UNSAFE_METHODS = %w[POST PATCH PUT DELETE].freeze

      # Handlers declared LAST are matched FIRST.
      rescue_from StandardError, with: :render_internal_error
      rescue_from ActiveRecord::RecordNotFound, with: -> { render_error(AppError.new("not_found")) }
      rescue_from ActionController::ParameterMissing, with: :render_missing_param
      rescue_from ActionDispatch::Http::Parameters::ParseError, with: -> { render_error(AppError.new("bad_request")) }
      rescue_from AppError, with: :render_error

      before_action :enforce_body_limits
      before_action :set_no_store
      before_action :authenticate_user!
      before_action :verify_csrf_for_cookie_callers

      # Catch-all route target for unknown paths under /api: JSON 404, regardless of authentication.
      skip_before_action :authenticate_user!, only: :route_not_found
      skip_before_action :verify_csrf_for_cookie_callers, only: :route_not_found

      def route_not_found
        raise AppError.new("not_found")
      end

      private

      def accepts_bearer? = true
      def cookie_writable? = false

      def authenticate_user!
        require_user!
      end

      # --- request guards ------------------------------------------------------------------------------

      def enforce_body_limits
        length = request.content_length.to_i
        raise AppError.new("payload_too_large") if length > MAX_BODY_BYTES
        raise AppError.new("unsupported_media_type") if length.positive? && !json_content_type?
      end

      def json_content_type?
        type = request.media_type.to_s
        type == "application/json" || type.end_with?("+json")
      end

      # Cookie-authenticated unsafe requests must prove same-origin intent with X-CSRF-Token (Bearer is exempt).
      def verify_csrf_for_cookie_callers
        return unless csrf_protection_enabled?
        return unless current_user && Current.auth_source == :cookie && UNSAFE_METHODS.include?(request.request_method)
        return if valid_authenticity_token?(session, request.headers["X-CSRF-Token"].to_s)

        raise AppError.new("csrf_failed")
      end

      def csrf_protection_enabled? = ActionController::Base.allow_forgery_protection

      def set_no_store
        response.set_header("Cache-Control", "no-store")
      end

      # --- helpers for subclasses ----------------------------------------------------------------------

      # Request body field as a String, else a 422 field error.
      def required_string(key)
        value = params[key]
        return value if value.is_a?(String) && value.present?

        raise AppError.validation({ key => [ I18n.t("errors.messages.blank") ] }, codes: { key => [ "blank" ] })
      end

      def raw_credential_token = bearer_token || cookie_token

      # --- rendering -----------------------------------------------------------------------------------

      def render_error(error)
        response.set_header("WWW-Authenticate", www_authenticate(error)) if error.status == 401 && error.code != "invalid_credentials"
        retry_after = error.details&.dig(:retry_after)
        response.set_header("Retry-After", retry_after.to_s) if retry_after
        render json: error.to_envelope(request_id: request.request_id), status: error.status
      end

      def www_authenticate(error)
        error.code == "invalid_token" ? 'Bearer error="invalid_token"' : "Bearer"
      end

      def render_missing_param(exception)
        key = exception.param.to_s
        render_error(AppError.validation({ key => [ I18n.t("errors.messages.blank") ] }, codes: { key => [ "blank" ] }))
      end

      def render_internal_error(exception)
        Rails.error.report(exception, handled: true, severity: :error, source: "api")
        Rails.logger.error("#{exception.class}: #{exception.message}\n#{exception.backtrace&.first(15)&.join("\n")}")
        details = Rails.env.local? ? { exception: exception.class.name, exception_message: exception.message } : nil
        render_error(AppError.new("internal_error", details: details))
      end
    end
  end
end
