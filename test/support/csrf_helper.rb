# CSRF is off in the test environment by default; tests that care switch it on for their duration.
module CsrfHelper
  def with_forgery_protection
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    yield
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end

  # Loads an HTML page and returns the token from <meta name="csrf-token">.
  def csrf_token_from_page(path = "/anmelden")
    get path
    css_select("meta[name=csrf-token]").first["content"]
  end
end
