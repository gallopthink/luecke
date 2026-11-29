require "test_helper"
require "tmpdir"

class Maintenance::DatabaseBackupTest < ActiveSupport::TestCase
  B = Maintenance::DatabaseBackup
  # VACUUM INTO runs on the connection of the database being backed up; here a plain SQLite3 handle stands in for it.
  Conn = Struct.new(:db) do
    def execute(sql) = db.execute(sql)
    def quote(s) = "'#{s.to_s.gsub("'", "''")}'"
  end

  def with_db
    Dir.mktmpdir do |dir|
      path = File.join(dir, "development.sqlite3")
      db = SQLite3::Database.new(path)
      db.execute("PRAGMA journal_mode=WAL")
      db.execute("CREATE TABLE attempts (id INTEGER PRIMARY KEY, answer TEXT)")
      100.times { |i| db.execute("INSERT INTO attempts (answer) VALUES (?)", [ "Antwort #{i}" ]) }
      yield dir, path, db
    ensure
      db&.close
    end
  end

  test "a backup is a checked, gzipped copy that a restore puts back, moving the current file aside" do
    with_db do |dir, path, db|
      out = File.join(dir, "backups")
      backup = B.call(reason: "start", source: path, into: out, connection: Conn.new(db))
      assert backup.end_with?("-start.sqlite3.gz")
      assert_empty Dir[File.join(out, "*.part")]

      db.execute("DELETE FROM attempts") # progress lost ...
      db.close
      Rails.stub(:root, Pathname.new(dir)) do
        B.restore!(backup, target: path, pid_file: File.join(dir, "none.pid"))
      end
      restored = SQLite3::Database.new(path)
      assert_equal 100, restored.execute("SELECT COUNT(*) FROM attempts").first.first # ... and back
      restored.close
      assert_equal 1, Dir[File.join(dir, "storage", "_replaced", "*", "development.sqlite3")].size, "the replaced file is kept"
    end
  end

  test "a restore refuses while the server is running" do
    with_db do |dir, path, db|
      backup = B.call(source: path, into: File.join(dir, "b"), connection: Conn.new(db))
      pid = File.join(dir, "server.pid")
      File.write(pid, Process.pid.to_s)
      assert_raises(B::Error) { B.restore!(backup, target: path, pid_file: pid) }
    end
  end

  test "pruning keeps the newest ones plus one per day" do
    Dir.mktmpdir do |dir|
      now = Time.current
      40.times do |i|
        f = File.join(dir, "development-#{i}.sqlite3.gz")
        File.write(f, "x")
        t = now - (i * 6).hours
        File.utime(t, t, f)
      end
      B.prune(dir)
      left = B.list(into: dir)
      assert_operator left.size, :<=, B::KEEP_RECENT + B::KEEP_DAILY
      assert_includes left, File.join(dir, "development-0.sqlite3.gz")
      assert_equal left.map { |f| File.mtime(f).to_date }.uniq.size, [ left.map { |f| File.mtime(f).to_date }.uniq.size, B::KEEP_DAILY ].min
    end
  end
end
