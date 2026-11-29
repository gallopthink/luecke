require "yaml"

module Learning
  # Per rule-context frame counts from data/grammar/frame_coverage.yaml (linguist tooling output). The frame window of
  # AC-21 is W = min(15, frames_at_level - 1); the file stores it as `window`.
  class FrameCoverage
    MAX_WINDOW = 15

    def self.load_file(path)
      return new({}) unless File.exist?(path)

      new(YAML.safe_load_file(path, aliases: true).fetch("coverage", {}))
    end

    # The shipped data file, parsed once.
    def self.shipped
      @shipped ||= load_file(File.expand_path("../../data/grammar/frame_coverage.yaml", __dir__))
    end

    def initialize(coverage)
      @coverage = coverage
    end

    def frames(code) = @coverage.dig(code, "frames_band")

    # nil when the file does not know the RC (callers then derive it from the pool they hold).
    def window(code)
      entry = @coverage[code] or return nil
      return entry["window"].to_i.clamp(0, MAX_WINDOW) if entry["window"]

      [ MAX_WINDOW, entry["frames_band"].to_i - 1 ].min.clamp(0, MAX_WINDOW)
    end

    def self.window_for_count(frame_count) = [ MAX_WINDOW, frame_count - 1 ].min.clamp(0, MAX_WINDOW)
  end
end
