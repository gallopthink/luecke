# One JSON line per request (docs/02-architecture.md 7.4). Logs carry request ids and public user ids, never
# emails, passwords or answers (see filter_parameter_logging.rb).
Rails.application.configure do
  config.lograge.enabled = Rails.env.production? || ENV["LOGRAGE"] == "1"
  config.lograge.formatter = Lograge::Formatters::Json.new
  config.lograge.custom_options = lambda do |event|
    {
      request_id: event.payload[:request_id],
      user_id: event.payload[:user_id],
      params: event.payload[:params]&.except("controller", "action", "format", "utf8", "authenticity_token")
    }.compact
  end
end
