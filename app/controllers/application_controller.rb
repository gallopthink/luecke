class ApplicationController < ActionController::Base
  include Identified
  include Authorization

  # CSRF on for every HTML controller (docs/02-architecture.md 7.1).
  protect_from_forgery with: :exception

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  rescue_from ActionController::InvalidAuthenticityToken do
    render plain: I18n.t("errors.api.csrf_failed"), status: :forbidden
  end
  rescue_from AppError, with: :render_app_error

  # development: a backup if the hourly one stopped (Maintenance::DatabaseBackup.ensure_recent!); cheap, never blocks the page
  after_action { Maintenance::DatabaseBackup.ensure_recent! rescue nil } if Rails.env.development?

  private

  # The web UI creates the guest lazily, at the first state-changing click (docs/02-architecture.md 13.6).
  def ensure_identity!
    return current_user if current_user

    result = Accounts::GuestBootstrap.call(client: "web", user_agent: request.user_agent)
    write_identity_cookie(result.issued.raw)
    Current.user = result.user
    Current.auth_token = result.issued.record
    Current.auth_source = :cookie
    result.user
  end

  # HTML twin of the API envelope: a short German message, mapped to the matching status.
  # Field messages of a validation_failed error, flattened for the form error list.
  # A fragment such as "ist zu kurz (mindestens 10 Zeichen)" gets the name of its field in front ("Passwort ist zu kurz ..."), so the
  # summary reads on its own (D-8). Whole sentences (they start with a capital) stay as they are.
  def error_messages(error)
    fields = error.details&.dig(:fields)
    if fields.present?
      labeled = fields.to_h.to_h { |field, messages| [ field.to_s, Array(messages).map { |m| named_field_message(field, m) } ] }
      @field_errors = labeled
      labeled.values.flatten
    else
      [ error.message ]
    end
  end

  def named_field_message(field, message)
    label = I18n.t("ui.forms.field_names.#{field}", default: nil)
    label && message.to_s.match?(/\A\p{Ll}/) ? "#{label} #{message}" : message.to_s
  end

  # Anonymous visitors are sent to the start page; a signed-in user without the right gets the calm 403 page; ids that are not
  # theirs (or do not exist) get the 404 page, never a hint that the thing exists.
  def render_app_error(error)
    case error.code
    when "unauthenticated", "invalid_token"
      redirect_to root_path, alert: error.message
    when "forbidden"
      render "errors/forbidden", status: :forbidden, formats: :html
    when "not_found", "invalid_invite_code"
      render "errors/not_found", status: :not_found, formats: :html
    when "pool_empty", "service_unavailable"
      render "errors/internal_error", status: error.status, formats: :html
    else
      render plain: error.message, status: error.status
    end
  end

  # A local path from user input ("rangliste", "/gruppen", "g/K7M2QX9R") that may be redirected to, else nil. Never an absolute URL.
  LOCAL_PATH = %r{\A/?((?:rangliste(?:/themen(?:/[a-z0-9_-]+)?)?|gruppen(?:/grp_[A-Za-z0-9]+)?|g/[0-9A-Za-z-]+|konto|staerken))\z}

  def local_path(raw)
    match = LOCAL_PATH.match(raw.to_s)
    match && "/#{match[1]}"
  end
end
