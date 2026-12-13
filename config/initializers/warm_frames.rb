# The first frames.for_rc call builds the frame -> rule-context index (about 4 seconds: every frame is expanded through the Inflector). Without this
# warm-up the first "next question" that needs a top-up pays that price, and in development again after every code reload.
# not on the small container (RUN_PREPARE_ON_BOOT, 512 MB): the index is built on first use instead of next to the data load
unless Rails.env.test? || ENV["SKIP_WARM_FRAMES"] == "1" || ENV["RUN_PREPARE_ON_BOOT"] == "1" || Rails.const_defined?(:Console) || File.basename($PROGRAM_NAME) == "rake"
  Rails.application.config.to_prepare do
    Thread.new do
      Rails.application.executor.wrap { Grammar::Registry.current.frames.rc_codes("") }
    rescue StandardError => e
      Rails.logger.warn("frame warm-up failed: #{e.class}: #{e.message}")
    end
  end
end
