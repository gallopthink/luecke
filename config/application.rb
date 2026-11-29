require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
# require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
# require "action_mailbox/engine"
# require "action_text/engine"
require "action_view/railtie"
require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Lucke
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    config.time_zone = "Berlin"
    config.i18n.default_locale = :de
    config.i18n.available_locales = [ :de ]
    config.i18n.fallbacks = false
    config.i18n.load_path += Dir[Rails.root.join("config/locales/**/*.yml")]

    # One process, one machine in v1: in-process cache (rack-attack counters, leaderboard cache).
    config.cache_store = :memory_store, { size: 64 * 1024 * 1024 }

    # Background jobs: Solid Queue in the primary database (see db/migrate/*_create_solid_queue_tables.rb).
    config.active_job.queue_adapter = :solid_queue

    # Transport/security headers that are not covered by Rails defaults. CSP lives in its initializer.
    config.action_dispatch.default_headers = {
      "X-Frame-Options" => "DENY",
      "X-Content-Type-Options" => "nosniff",
      "Referrer-Policy" => "same-origin",
      "Permissions-Policy" => "camera=(), microphone=(), geolocation=(), payment=()"
    }

    # Calm, German error pages from ErrorsController (routes /404 and /500).
    config.exceptions_app = routes

    # Server-side semantic version string shown by /api/v1/health.
    config.x.version = ENV.fetch("APP_VERSION", "dev")

    # Real client IP for throttles: see config/initializers/rack_attack.rb and docs/02-architecture.md 13.6.
    config.x.client_ip_header = ENV["CLIENT_IP_HEADER"].presence
    config.x.trusted_proxy = ENV["TRUSTED_PROXY"] == "1"
  end
end
