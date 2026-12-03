require "zlib"
require "fileutils"

module Maintenance
  # Snapshots of the local SQLite database (development; production runs on Postgres and is skipped). Made by Rails itself through
  # SQLite (`VACUUM INTO`): a consistent copy even while the app is running, never a raw file copy. Every snapshot is checked
  # (PRAGMA integrity_check) before it is kept, then gzipped into storage/backups/.
  #
  #   Maintenance::DatabaseBackup.call(reason: "hourly")   -> path of the new backup, or nil (not SQLite / no database file)
  #   Maintenance::DatabaseBackup.restore!(path)            -> puts a backup in place (the server must be stopped; the current
  #                                                            files are moved to storage/_replaced/<time>/, never deleted)
  #
  # Kept: the KEEP_RECENT newest backups plus the newest one of each of the last KEEP_DAILY days.
  module DatabaseBackup
    KEEP_RECENT = 12
    KEEP_DAILY = 14

    class Error < StandardError; end

    module_function

    def dir = Rails.root.join("storage", "backups")

    # Absolute path of the primary SQLite database, or nil for another adapter.
    def source_path
      cfg = ActiveRecord::Base.connection_db_config
      return nil unless cfg.adapter.to_s.start_with?("sqlite")

      File.expand_path(cfg.database, Rails.root)
    end

    def call(reason: "manual", at: Time.current, source: source_path, into: dir, connection: ActiveRecord::Base.connection)
      return nil if source.nil? || !File.exist?(source)

      FileUtils.mkdir_p(into)
      name = "#{File.basename(source, '.sqlite3')}-#{at.strftime('%Y%m%d-%H%M%S')}-#{reason.to_s.gsub(/[^a-z0-9_-]/i, '')}"
      raw = File.join(into, "#{name}.sqlite3.part")
      connection.execute("VACUUM INTO #{connection.quote(raw)}")
      raise Error, "backup #{name} failed the integrity check (kept as #{raw})" unless intact?(raw)

      target = File.join(into, "#{name}.sqlite3.gz")
      Zlib::GzipWriter.open("#{target}.part") { |gz| File.open(raw, "rb") { |f| IO.copy_stream(f, gz) } }
      File.rename("#{target}.part", target)
      File.delete(raw)
      prune(into)
      target
    end

    # The hourly job runs in Solid Queue's scheduler inside Puma, and that scheduler dies when the Mac sleeps (its heartbeat goes stale, it is
    # pruned and never restarted): on 2026-12-02 no backup was made from 17:07 to the next morning. So every request also checks: no
    # backup for STALE_AFTER -> one is made in a background thread (development only, one at a time).
    STALE_AFTER = 70 * 60
    RUNNING = Concurrent::AtomicBoolean.new(false)

    def ensure_recent!(at: Time.current, into: dir, enabled: Rails.env.development?, backup: ->(path) { call(reason: "catchup", into: path) })
      return false unless enabled
      latest = list(into: into).first
      return false if latest && File.mtime(latest) > at - STALE_AFTER
      return false unless RUNNING.make_true

      Thread.new do
        Rails.application.executor.wrap { backup.call(into) }
      rescue StandardError => e
        Rails.logger.warn("[backup] catch-up backup failed: #{e.class}: #{e.message}")
      ensure
        RUNNING.make_false
      end
      true
    end

    def intact?(path)
      db = SQLite3::Database.new(path, readonly: true)
      db.execute("PRAGMA integrity_check").flatten == [ "ok" ]
    rescue SQLite3::Exception
      false
    ensure
      db&.close
    end

    def list(into: dir) = Dir[File.join(into, "*.sqlite3.gz")].sort_by { |f| File.mtime(f) }.reverse

    def prune(into)
      files = list(into: into)
      keep = files.first(KEEP_RECENT) | files.group_by { |f| File.mtime(f).to_date }.values.map(&:first).first(KEEP_DAILY)
      (files - keep).each { |f| File.delete(f) }
    end

    # Replaces the database with a backup. Refuses while a Rails server of this app is running (tmp/pids/server.pid).
    def restore!(backup, target: source_path, pid_file: Rails.root.join("tmp", "pids", "server.pid"))
      raise Error, "not a SQLite database" if target.nil?
      raise Error, "backup not found: #{backup}" unless File.exist?(backup.to_s)
      raise Error, "stop the server (bin/dev) first" if server_running?(pid_file)

      unpacked = "#{target}.restore"
      Zlib::GzipReader.open(backup.to_s) { |gz| File.open(unpacked, "wb") { |f| IO.copy_stream(gz, f) } }
      raise Error, "backup #{backup} is damaged" unless intact?(unpacked)

      aside = Rails.root.join("storage", "_replaced", Time.current.strftime("%Y%m%d-%H%M%S"))
      FileUtils.mkdir_p(aside)
      [ target, "#{target}-wal", "#{target}-shm" ].each { |f| FileUtils.mv(f, aside) if File.exist?(f) }
      File.rename(unpacked, target)
      target
    end

    def server_running?(pid_file)
      return false unless File.exist?(pid_file)

      Process.kill(0, File.read(pid_file).to_i)
      true
    rescue Errno::ESRCH, Errno::EPERM, ArgumentError
      false
    end
  end
end
