source "https://rubygems.org"
ruby ">= 3.3.6"

gem "rails", "~> 8.1.4"
gem "propshaft"
gem "puma", ">= 6.0"
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"
gem "bcrypt", "~> 3.1"
gem "solid_queue", "~> 1.7"
gem "rack-attack", "~> 6.8"
gem "rails-i18n", "~> 8.1"
gem "lograge", "~> 0.15"
gem "bootsnap", require: false
gem "thruster", require: false
gem "tzinfo-data", platforms: %i[windows jruby]

# Production only. Not installed in the build environment (no Postgres server, bundle config without production).
group :production do
  gem "pg", "~> 1.5"
end

group :development, :test do
  gem "sqlite3", ">= 2.1"
  gem "debug", platforms: %i[mri windows], require: "debug/prelude"
  gem "brakeman", require: false
  gem "bundler-audit", require: false
  gem "rubocop-rails-omakase", require: false
end

group :development do
  gem "web-console"
end

group :test do
  gem "minitest", "~> 5.25"
  gem "webmock"
  gem "json_schemer", "~> 2.5"
  gem "capybara"
  gem "selenium-webdriver"
  gem "axe-core-capybara"
  gem "i18n-tasks"
  gem "climate_control"
  gem "simplecov", require: false
end
