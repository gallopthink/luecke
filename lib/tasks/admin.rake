# The ONLY way to grant or revoke the admin role (docs/08-design-gate-decisions.md, architecture 7.1):
#   bin/rails admin:grant  EMAIL=you@example.org CONFIRM=1
#   bin/rails admin:revoke EMAIL=you@example.org
# Without CONFIRM=1 the task only prints which account it would change.
namespace :admin do
  desc "Grant the admin role to a registered account (EMAIL=..., CONFIRM=1)"
  task grant: :environment do
    user = Accounts::AdminRole.find_registered!(ENV["EMAIL"].to_s)
    puts "Account #{user.public_id}, created #{user.created_at.utc.iso8601}, role: #{user.role}"
    abort "Not changed. Re-run with CONFIRM=1 if this is the intended account." unless ENV["CONFIRM"] == "1"

    Accounts::AdminRole.grant!(ENV["EMAIL"].to_s)
    puts "Granted admin to #{user.public_id}."
  rescue Accounts::AdminRole::Error => e
    abort e.message
  end

  desc "Revoke the admin role (EMAIL=...)"
  task revoke: :environment do
    user = Accounts::AdminRole.revoke!(ENV["EMAIL"].to_s)
    puts "Revoked admin from #{user.public_id}."
  rescue Accounts::AdminRole::Error => e
    abort e.message
  end
end
