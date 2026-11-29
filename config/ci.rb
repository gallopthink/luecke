# Run using bin/ci
require "etc"

CI.run do
  step "Setup", "bin/setup --skip-server"

  step "Style: Ruby", "bin/rubocop"
  step "Security: Gem audit", "bin/bundler-audit"
  step "Security: Importmap vulnerability audit", "bin/importmap audit"
  step "Security: Brakeman code analysis", "bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error"
  step "I18n: health", "bundle exec i18n-tasks health"
  step "Grammar data: check", "python3 script/grammar/validate_all.py" if File.exist?("script/grammar/validate_all.py")

  step "Tests: Rails", "bin/rails test"
  step "Tests: Seeds", "env RAILS_ENV=test bin/rails db:seed:replant"

  # System tests need Chrome; they skip themselves when no browser is available.
  step "Tests: System", "bin/rails test:system"
end
