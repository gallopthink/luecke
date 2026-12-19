ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "minitest/mock"
require "webmock/minitest"
require "climate_control"

if ENV["COVERAGE"] == "1"
  require "simplecov"
  SimpleCov.start("rails")
end

Dir[Rails.root.join("test/support/*.rb")].sort.each { |file| require file }

# No network in tests: every external call (Claude API, SMTP is not HTTP) must be stubbed explicitly.
WebMock.disable_net_connect!(allow_localhost: true)

module ActiveSupport
  class TestCase
    # Parallel workers each get their own SQLite file (test-0.sqlite3, ...).
    parallelize(workers: :number_of_processors)

    # The table is `masteries`, the model UserMastery.
    set_fixture_class masteries: UserMastery
    fixtures :all

    include Builders
    include FixtureTokens::Access

    setup do
      Rack::Attack.cache.store.clear
      Current.reset
      ActionMailer::Base.deliveries.clear
      Learning::DeclIndex.reset! # sentences differ per test
      Learning::WordDrillPlay.reset_live_tokens! # live sentences differ per test
    end
  end
end

class ActionDispatch::IntegrationTest
  include OpenapiAssertions
  include ApiHelper
  include CsrfHelper
end
