module Maintenance
  # Hourly snapshot of the local SQLite database (config/recurring.yml, development). See Maintenance::DatabaseBackup.
  class BackupDatabaseJob < ApplicationJob
    queue_as :default

    def perform = DatabaseBackup.call(reason: "hourly")
  end
end
