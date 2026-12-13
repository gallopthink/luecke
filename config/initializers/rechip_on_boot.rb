# Stored exercises carry a copy of their chips. When the chip rule (lib/grammar/inflector.rb) or the lexicon changes, the copies are recomputed
# automatically at the next boot, so nobody has to run grammar:seed by hand. Idempotent and cheap: a digest marker in ar_internal_metadata
# skips the work when nothing changed. Skipped in test and while rake/db tasks run (they call Content::Rechip themselves).
Rails.application.config.after_initialize do
  # in a container that starts with RUN_PREPARE_ON_BOOT, data_sync_on_boot.rb does the rechip as part of its data load
  next if Rails.env.test? || ENV["SKIP_RECHIP_ON_BOOT"] == "1" || ENV["RUN_PREPARE_ON_BOOT"] == "1" || File.basename($PROGRAM_NAME).start_with?("rake") || ARGV.any? { |a| a.start_with?("db:", "assets:", "grammar:", "exercises:") }

  # In a background thread: a full rechip takes minutes, and run inline it kept the server from answering at all after a restart
  # (owner, 2026-12-09: "wtf is going with the server no response"). Requests are served meanwhile; the copies update when it finishes.
  Thread.new do
    Rails.application.executor.wrap do
      ActiveRecord::Base.connection_pool.with_connection do |conn|
        next unless conn.table_exists?(:exercises) && conn.table_exists?(:ar_internal_metadata)

        meta = ActiveRecord::Base.connection_pool.internal_metadata
        files = [ Rails.root.join("lib/grammar/inflector.rb"), Rails.root.join("data/grammar/lexicon.yaml"), Rails.root.join("data/grammar/paradigms.yaml"), Rails.root.join("data/grammar/frames.yaml"), Rails.root.join("lib/content/plausibility.rb"), Rails.root.join("lib/content/tail_audit.rb") ]
        digest = Digest::SHA256.hexdigest(files.map { |f| File.exist?(f) ? File.read(f) : "" }.join("\0"))
        next if meta[:lucke_chip_digest] == digest

        Rails.logger.info("rechip on boot: started in the background")
        result = Content::Rechip.call
        meta[:lucke_chip_digest] = digest
        Rails.logger.info("rechip on boot: #{result.to_h}")
      end
    end
  rescue StandardError => e
    Rails.logger.warn("rechip on boot skipped: #{e.class}: #{e.message}")
  end
end
