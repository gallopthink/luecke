# Target of config.exceptions_app (routes /404 and /500): calm, German, correct status. Browsers get the styled page,
# everything else (API clients, curl) a one-line text.
class ErrorsController < ApplicationController
  skip_forgery_protection
  skip_before_action :resolve_identity

  def not_found = render_error(:not_found, "errors.api.not_found")
  def internal_error = render_error(:internal_error, "errors.api.internal_error", status: :internal_server_error)

  private

  def render_error(template, key, status: :not_found)
    if request.format.html? || request.format.nil?
      render template, status: status, formats: :html
    else
      render plain: I18n.t(key), status: status
    end
  end
end
