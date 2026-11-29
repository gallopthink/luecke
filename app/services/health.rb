# GET /api/v1/health (docs/api-contract.md 2.11). The database is the only hard dependency:
# a dead database is 503 "down"; a missing queue heartbeat or an empty pool only degrades (still 200).
class Health
  QUEUE_HEARTBEAT_MAX_AGE = 2.minutes

  Result = Data.define(:status, :checks) do
    def http_status = status == "down" ? 503 : 200
  end

  def self.check(at: Time.current)
    database = database_check
    queue = database == "ok" ? queue_check(at) : "down"
    pool = database == "ok" ? pool_check : "empty"
    status = if database != "ok" then "down"
    elsif queue == "down" || pool == "empty" then "degraded"
    else "ok"
    end
    Result.new(status: status, checks: { database: database, queue: queue, pool: pool })
  end

  def self.database_check
    ActiveRecord::Base.connection.select_value("SELECT 1")
    "ok"
  rescue StandardError
    "down"
  end

  # `disabled` when no Solid Queue supervisor is expected in this process environment.
  def self.queue_check(at)
    return "disabled" unless queue_expected?

    SolidQueue::Process.where("last_heartbeat_at > ?", at - QUEUE_HEARTBEAT_MAX_AGE).exists? ? "ok" : "down"
  rescue StandardError
    "down"
  end

  def self.queue_expected?
    ENV["SOLID_QUEUE_IN_PUMA"].present? || Rails.env.production?
  end

  def self.pool_check
    Exercise.servable.exists? ? "ok" : "empty"
  end
end
