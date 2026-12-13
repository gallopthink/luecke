# First-run data (idempotent): the grammar rule-contexts, the linguist's seed sentences and a mock-generated pool so a fresh
# checkout is playable without any API key (docs/02-architecture.md 10, AC-24).
#
#   bin/rails db:seed                  # rule-contexts + seeds + mock pool of PER_RC (default 20) active sentences per rule-context
#   PER_RC=40 bin/rails db:seed        # a bigger pool (about 4 minutes)
#   SKIP_POOL_FILL=1 bin/rails db:seed # rule-contexts and seeds only
#
# The test environment never seeds (tests build what they need).
return if Rails.env.test?
# the container start (bin/docker-entrypoint) leaves the data to the background job after the server is up (data_sync_on_boot.rb)
return if ENV["LUECKE_SEED_IN_BACKGROUND"] == "1"

Rails.application.load_tasks unless Rake::Task.task_defined?("grammar:seed")
Rake::Task["grammar:seed"].invoke
unless ENV["SKIP_POOL_FILL"] == "1"
  ENV["PER_RC"] ||= "20"
  Rake::Task["pool:fill_mock"].invoke
end
puts "pool: #{Content::Pool.stats[:total_active]} active sentences in #{Content::Pool.stats[:rcs_with_active]} rule-contexts"
