# System tests (Capybara + headless Chrome) run only where a browser and a driver exist
# (docs/02-architecture.md 8.2). Elsewhere they skip with a message instead of failing.
module BrowserAvailability
  CHROME_CANDIDATES = %w[
    /usr/bin/chromium /usr/bin/chromium-browser /usr/bin/google-chrome /usr/bin/google-chrome-stable
    /opt/pw-browsers/chromium-*/chrome-linux/chrome
  ].freeze

  class << self
    def chrome_path
      return ENV["CHROME_BIN"] if ENV["CHROME_BIN"].present? && File.executable?(ENV["CHROME_BIN"])

      CHROME_CANDIDATES.flat_map { |pattern| Dir[pattern] }.find { |p| File.executable?(p) } ||
        %w[chromium chromium-browser google-chrome].filter_map { |bin| which(bin) }.first
    end

    def driver_path
      return ENV["CHROMEDRIVER_BIN"] if ENV["CHROMEDRIVER_BIN"].present? && File.executable?(ENV["CHROMEDRIVER_BIN"])

      which("chromedriver")
    end

    def available? = !chrome_path.nil? && !driver_path.nil? && versions_match?

    # chromedriver refuses a browser of another major version, so a mismatch counts as "no browser".
    def versions_match?
      major(chrome_path) == major(driver_path)
    end

    def skip_reason = "No Chrome/Chromium + chromedriver found (set CHROME_BIN / CHROMEDRIVER_BIN); browser tests skipped"

    private

    def major(binary)
      `#{binary} --version 2>/dev/null`[/(\d+)\.\d+\.\d+\.\d+/, 1]
    rescue StandardError
      nil
    end

    def which(bin)
      ENV.fetch("PATH", "").split(File::PATH_SEPARATOR).map { |dir| File.join(dir, bin) }.find { |p| File.executable?(p) }
    end
  end
end
