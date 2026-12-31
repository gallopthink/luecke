# Development: new migrations run by themselves on the next page load, after a backup of the database, instead of the "pending
# migrations" page (owner, 2026-12-06: "run the migration yourself from now on"). Changes arrive in the project folder while the server
# runs; bin/dev only migrates at start. A failing migration still shows its error page and is tried again on the next request.
if Rails.env.development?
  class AutoMigrate
    def initialize(app)
      @app = app
      @mutex = Mutex.new
      @seen = nil
    end

    def call(env)
      stamp = migration_stamp
      if stamp != @seen
        @mutex.synchronize do
          next if stamp == @seen

          ActiveRecord::Base.connection_pool.with_connection do
            if ActiveRecord::Base.connection_pool.migration_context.needs_migration?
              Maintenance::DatabaseBackup.call(reason: "migrate") rescue Rails.logger.warn("auto-migrate: backup failed: #{$!.message}")
              ActiveRecord::Tasks::DatabaseTasks.migrate
              ActiveRecord::Tasks::DatabaseTasks.dump_schema(ActiveRecord::Base.connection_db_config) rescue nil
              Learning::PoolCache.clear! # a migration can retire or move sentences
              Rails.logger.info("auto-migrate: done")
            end
          end
          @seen = stamp
        end
      end
      @app.call(env)
    end

    private

    def migration_stamp
      files = Dir[Rails.root.join("db/migrate/*.rb")]
      [ files.size, files.map { |f| File.basename(f) }.max ]
    end
  end

  Rails.application.config.middleware.insert_before ActiveRecord::Migration::CheckPending, AutoMigrate
end
