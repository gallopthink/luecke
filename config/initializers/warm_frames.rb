# The first frames.for_rc call builds the frame -> rule-context index (about 4 seconds: every frame is expanded through the Inflector). Without this
# warm-up the first "next question" that needs a top-up pays that price, and in development again after every code reload.
# not on the small container (RUN_PREPARE_ON_BOOT, 512 MB): the index is built on first use instead of next to the data load
unless Rails.env.test? || ENV["SKIP_WARM_FRAMES"] == "1" || ENV["RUN_PREPARE_ON_BOOT"] == "1" || Rails.const_defined?(:Console) || File.basename($PROGRAM_NAME) == "rake"
  Rails.application.config.to_prepare do
    Thread.new do
      Rails.application.executor.wrap do
        Grammar::Registry.current.frames.rc_codes("")
        # the pool answers a round start needs (Learning::PoolCache): computed here, not while the learner waits
        Learning::DeclIndex.warm!
        Learning::StateLoader::CEFR.each { |lv| Learning::StateLoader.send(:trigger_counts, lv) }
      end
    rescue StandardError => e
      Rails.logger.warn("frame warm-up failed: #{e.class}: #{e.message}")
    end
  end
end
