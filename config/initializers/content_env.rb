# Warn at boot about environment variables the content pipeline no longer (or never) read, so a typo in .env cannot silently
# leave the daily budget or the model at its default.
Rails.application.config.after_initialize do
  Content::Settings.legacy_env_warnings.each { |w| Rails.logger.warn("[content] #{w}") }
end
