require "test_helper"
require "open3"

# Production boot safety (D: production hardening): checked in a child process because the environment is fixed at boot.
class ProductionConfigTest < ActiveSupport::TestCase
  def boot(env, code = "puts :booted")
    base = { "RAILS_ENV" => "production", "SECRET_KEY_BASE" => "x" * 64, "DATABASE_URL" => "sqlite3:storage/test.sqlite3", "RAILS_LOG_LEVEL" => "fatal" }
    out, err, status = Open3.capture3(base.merge(env), "bin/rails", "runner", code, chdir: Rails.root.to_s)
    [ out + err, status ]
  end

  test "production refuses to boot without APP_HOST" do
    out, status = boot({ "APP_HOST" => "" })
    assert_not status.success?
    assert_match(/APP_HOST is required/, out)
  end

  test "production boots with APP_HOST, allows only that host (and /up), and logs mail without SMTP" do
    code = <<~RUBY
      puts Rails.application.config.hosts.map(&:to_s).inspect
      puts ActionMailer::Base.delivery_method
      puts Rails.application.config.host_authorization[:exclude].call(Struct.new(:path).new("/up"))
    RUBY
    out, status = boot({ "APP_HOST" => "lucke.example.org" }, code)
    assert status.success?, out
    assert_includes out, "lucke.example.org"
    assert_match(/^log$/, out)
    assert_match(/^true$/, out)
  end

  test "SECRET_KEY_BASE_DUMMY (asset precompilation) does not need APP_HOST" do
    out, status = boot({ "APP_HOST" => "", "SECRET_KEY_BASE_DUMMY" => "1" })
    assert status.success?, out
  end
end
