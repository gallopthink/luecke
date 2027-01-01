require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.action_controller.perform_caching = true
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # TLS terminates at the platform proxy (Fly/Render). FORCE_SSL=0 only behind plain HTTP (docker compose).
  config.assume_ssl = true
  config.force_ssl = ENV.fetch("FORCE_SSL", "1") != "0"
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  config.log_tags = [ :request_id ]
  config.logger = ActiveSupport::TaggedLogging.logger($stdout)
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
  config.silence_healthcheck_path = "/up"
  config.active_support.report_deprecations = false

  config.cache_store = :memory_store, { size: 64 * 1024 * 1024 }
  config.active_job.queue_adapter = :solid_queue

  # APP_HOST feeds the mailer links and the host allow-list; running without it would mail links to nowhere and accept any Host
  # header. Asset precompilation (SECRET_KEY_BASE_DUMMY=1, e.g. in a Docker build) has no runtime environment and is exempt.
  # On Render the service's own onrender.com host name stands in when no APP_HOST is set.
  ENV["APP_HOST"] = ENV["RENDER_EXTERNAL_HOSTNAME"] if ENV["APP_HOST"].blank? && ENV["RENDER_EXTERNAL_HOSTNAME"].present?
  if ENV["APP_HOST"].blank? && ENV["SECRET_KEY_BASE_DUMMY"].blank?
    raise "APP_HOST is required in production (the public host name, e.g. lucke.example.org)"
  end

  # Mail (password reset). Delivery is env driven; without SMTP_ADDRESS mails are written to the log (delivery method :log).
  config.action_mailer.perform_caching = false
  config.action_mailer.default_url_options = { host: ENV["APP_HOST"], protocol: "https" }
  if ENV["SMTP_ADDRESS"].present?
    config.action_mailer.delivery_method = :smtp
    config.action_mailer.raise_delivery_errors = true
    config.action_mailer.smtp_settings = {
      address: ENV["SMTP_ADDRESS"],
      port: ENV.fetch("SMTP_PORT", 587).to_i,
      user_name: ENV["SMTP_USERNAME"],
      password: ENV["SMTP_PASSWORD"],
      authentication: :plain,
      enable_starttls_auto: true
    }
  else
    config.action_mailer.delivery_method = :log
  end

  config.i18n.fallbacks = false
  config.active_record.dump_schema_after_migration = false
  config.active_record.attributes_for_inspect = [ :id ]

  # Host allow-list (APP_HOST is required in production); /up stays reachable for platform health checks.
  app_host = ENV["APP_HOST"].presence
  # the public host, its www form (Render redirects it) and the service's own onrender.com name
  config.hosts = [ app_host, "www.#{app_host}", ENV["RENDER_EXTERNAL_HOSTNAME"] ].compact.uniq if app_host
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
