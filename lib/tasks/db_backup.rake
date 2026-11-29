namespace :db do
  desc "Back up the local SQLite database to storage/backups (REASON=start|manual)"
  task backup: :environment do
    path = Maintenance::DatabaseBackup.call(reason: ENV.fetch("REASON", "manual"))
    puts(path ? "db:backup: #{path}" : "db:backup: nothing to back up (not SQLite or no database yet)")
  end

  namespace :backups do
    desc "List the database backups, newest first"
    task list: :environment do
      Maintenance::DatabaseBackup.list.each { |f| puts "#{File.mtime(f).strftime('%Y-%m-%d %H:%M')}  #{(File.size(f) / 1_048_576.0).round(1)} MB  #{f}" }
    end

    desc "Restore a backup (FILE=path, default: the newest). Stop bin/dev first; the current database is moved aside, not deleted."
    task restore: :environment do
      file = ENV["FILE"].presence || Maintenance::DatabaseBackup.list.first or abort("no backup found")
      puts "db:backups:restore: #{Maintenance::DatabaseBackup.restore!(file)} restored from #{file}"
    end
  end
end
