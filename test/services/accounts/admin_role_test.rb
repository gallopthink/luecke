require "test_helper"
require "rake"

class Accounts::AdminRoleTest < ActiveSupport::TestCase
  test "grant and revoke change the role of a registered account" do
    Accounts::AdminRole.grant!("tom@example.org")
    assert users(:tom).reload.admin?
    Accounts::AdminRole.revoke!("TOM@example.org")
    refute users(:tom).reload.admin?
  end

  test "unknown email and guests are refused" do
    assert_raises(Accounts::AdminRole::Error) { Accounts::AdminRole.grant!("nobody@example.org") }
    guest_identity = Identity.new(user: users(:guest_new), provider: "password", uid: "guest@example.org", email: "guest@example.org", password: "long enough password")
    guest_identity.save!
    error = assert_raises(Accounts::AdminRole::Error) { Accounts::AdminRole.grant!("guest@example.org") }
    assert_match(/registrierte|registered/i, error.message)
    refute users(:guest_new).reload.admin?
  end

  test "the database rejects an admin guest even if the model is bypassed" do
    assert_raises(ActiveRecord::StatementInvalid) { users(:guest_new).update_columns(role: "admin") }
  end

  test "the model rejects an admin guest" do
    users(:guest_new).role = "admin"
    refute users(:guest_new).valid?
    assert users(:guest_new).errors[:role].any?
  end
end

class AdminRakeTaskTest < ActiveSupport::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("admin:grant")
    %w[admin:grant admin:revoke].each { |t| Rake::Task[t].reenable }
  end

  def run_task(name, **env)
    out = StringIO.new
    original = [ $stdout, $stderr ]
    $stdout = $stderr = out
    ClimateControl.modify(env.transform_keys(&:to_s)) { Rake::Task[name].invoke }
    out.string
  ensure
    $stdout, $stderr = original
    Rake::Task[name].reenable
  end

  test "admin:grant without CONFIRM prints the account and changes nothing" do
    error = assert_raises(SystemExit) { run_task("admin:grant", EMAIL: "tom@example.org", CONFIRM: nil) }
    refute error.success?
    refute users(:tom).reload.admin?
  end

  test "admin:grant with CONFIRM=1 grants and prints the public id" do
    out = run_task("admin:grant", EMAIL: "tom@example.org", CONFIRM: "1")
    assert_includes out, users(:tom).public_id
    assert users(:tom).reload.admin?
  end

  test "admin:grant aborts for unknown accounts" do
    assert_raises(SystemExit) { run_task("admin:grant", EMAIL: "nobody@example.org", CONFIRM: "1") }
  end

  test "admin:revoke removes the role" do
    out = run_task("admin:revoke", EMAIL: "admin@example.org")
    assert_includes out, users(:admin_user).public_id
    refute users(:admin_user).reload.admin?
  end

  test "there is no environment based auto grant" do
    ClimateControl.modify(ADMIN_EMAILS: "tom@example.org") do
      Accounts::Signup.call(email: "other@example.org", password: "a long enough password")
      refute users(:tom).reload.admin?
    end
    refute Rails.root.join("app").glob("**/*.rb").any? { |f| f.read.include?("ADMIN_EMAILS") }
  end
end
