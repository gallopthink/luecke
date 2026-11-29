# Guards used by HTML and API controllers. Each raises AppError; the controllers' rescue_from turns that into the
# right response (JSON envelope or redirect + flash).
module Authorization
  extend ActiveSupport::Concern

  private

  def require_user!
    return if current_user

    raise AppError.new(Current.auth_error == :invalid_token ? "invalid_token" : "unauthenticated")
  end

  def require_registered!
    require_user!
    raise AppError.new("forbidden") unless current_user.registered?
  end

  def require_admin!
    require_user!
    raise AppError.new("forbidden") unless current_user.admin?
  end

  def require_display_name!
    require_user!
    raise AppError.new("display_name_required") if current_user.display_name.blank?
  end
end
