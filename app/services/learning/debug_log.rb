module Learning
  # What the app recorded while handling one answer, for the owner's debug view (owner, 2026-12-13: "a debug mode only for me, where we
  # show how the classification is made and other repetition info"). Off unless a block runs inside DebugLog.collect.
  module DebugLog
    module_function

    def collect
      Thread.current[:lucke_debug] = []
      result = yield
      [ Thread.current[:lucke_debug], result ]
    ensure
      Thread.current[:lucke_debug] = nil
    end

    def note(entry)
      Thread.current[:lucke_debug]&.push(entry)
    end

    # A word-memory line as the debug view shows it.
    def stat_line(stat, at = Time.current)
      return nil unless stat

      { "attempts" => stat.attempts, "wrong" => stat.wrong, "streak" => stat.streak, "ewma" => stat.ewma_error.to_f.round(2),
        "last" => stat.last_result, "due" => stat.due_at&.iso8601, "needed" => WordDrillPlay.needed?(stat, at),
        "settled" => WordDrillPlay.settled?(stat), "learned" => WordMemory.learned?(stat), "risk" => WordDrillPlay.miss_risk(stat).round(2) }
    rescue StandardError
      nil
    end
  end
end
