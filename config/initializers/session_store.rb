# Rails session cookie: flash and CSRF only (functional, docs/02-architecture.md 13.8). Identity lives in `lucke_token`.
Rails.application.config.session_store :cookie_store,
  key: "_lucke_session", httponly: true, same_site: :lax, secure: Rails.env.production?
