# The grammar data of a container that has no release step (Render free plan, docker compose: RUN_PREPARE_ON_BOOT=1), loaded AFTER
# the server is up, in a background thread: rule-contexts, the chips of stored sentences, the seed sentences, the corpus pronouns and,
# on an empty pool, the offline mock sentences. Each step is logged and may fail on its own without taking the server down; the whole
# load runs only when the data files changed since the last successful load (digest in ar_internal_metadata) or the pool is empty.
# Owner, 2026-12-13: "the render free plan never renders, because you run some crazy shit at boot".
Rails.application.config.after_initialize do
  next unless ENV["RUN_PREPARE_ON_BOOT"] == "1" && !Rails.env.test?
  next if File.basename($PROGRAM_NAME).start_with?("rake") || ARGV.any? { |a| a.start_with?("db:", "assets:", "grammar:", "exercises:", "pool:") }
  next if defined?(Rails::Console)
  next unless defined?(Rails::Server) # only in the web server (bin/rails db:prepare loads the app too)

  Thread.new do
    sleep 5 # let Puma bind the port first
    Rails.application.executor.wrap do
      ActiveRecord::Base.connection_pool.with_connection do |conn|
        next unless conn.table_exists?(:exercises) && conn.table_exists?(:ar_internal_metadata)

        meta = ActiveRecord::Base.connection_pool.internal_metadata
        files = Dir[Rails.root.join("data/grammar/**/*.{yaml,yml}")].sort + %w[lib/grammar/inflector.rb lib/content/plausibility.rb lib/content/tail_audit.rb].map { |f| Rails.root.join(f).to_s }
        digest = Digest::SHA256.hexdigest(files.map { |f| File.exist?(f) ? File.read(f) : "" }.join("\0"))
        empty = Exercise.where(status: "active").none?
        next if meta[:lucke_data_digest] == digest && !empty

        log = ->(msg) { Rails.logger.info("[data sync] #{msg}") }
        step = lambda do |name, &blk|
          t = Time.now
          log.call("#{name}: #{blk.call.inspect[0, 300]} (#{(Time.now - t).round}s)")
          true
        rescue StandardError => e
          Rails.logger.error("[data sync] #{name} failed: #{e.class}: #{e.message}")
          false
        end
        ok = step.call("rule_contexts") { Content::RuleContextSync.call.to_h }
        # without the frame rebalancing: on the free instance (512 MB) the full rechip was killed for memory (2026-12-13, OOM at 19:53)
        ok &= step.call("rechip") { Content::Rechip.new(rebalance: false).call.to_h }
        GC.start
        ok &= step.call("seeds") { Content::SeedLoader.load!.to_h }
        GC.start
        if Exercise.where(status: "active").count < 500
          ok &= step.call("mock pool") { Content::MockFiller.new(per_rc: Integer(ENV.fetch("MOCK_POOL_PER_RC", 20)), seed: 1).call }
        end
        if ok
          meta[:lucke_data_digest] = digest
          meta[:lucke_chip_digest] = nil
        end
        log.call(ok ? "done" : "finished with errors (runs again at the next start)")
      end
    end
  rescue StandardError => e
    Rails.logger.error("[data sync] skipped: #{e.class}: #{e.message}")
  end
end
