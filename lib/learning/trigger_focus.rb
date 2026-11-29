module Learning
  # Which verbs and prepositions ("triggers") the learner works on right now. Pure.
  #
  # A trigger is a word that decides the form of the gap ("helfen" -> Dativ, "mit" -> Dativ). There are far too many to learn from rare, scattered
  # appearances, so a few are kept in focus at a time: they come back several times per round and across rounds until the learner has them
  # (learn_attempts attempts, the last learn_streak right), then the next ones follow. Learned ones return once after refresh_days.
  #
  #   TriggerFocus.call(stats:, counts:, now:, params:, seed:) -> ["verb:helfen", "prep:mit", ...]
  #     stats   { "verb:helfen" => { n:, correct:, last_at: Time, recent: [true, false, ...] (newest first) } }
  #     counts  { "verb:helfen" => number of servable exercises at the learner's level }
  module TriggerFocus
    TRIVIAL = %w[verb:sein verb:werden verb:bleiben].freeze # always nominative: nothing to memorise
    KINDS = %w[verb prep].freeze

    module_function

    def trigger?(key) = KINDS.include?(key.to_s.split(":", 2).first) && !TRIVIAL.include?(key.to_s)

    def learned?(stat, params)
      t = params.trigger
      return false unless stat && stat[:n] >= t.learn_attempts

      last = stat[:recent].first(t.learn_streak)
      last.size == t.learn_streak && last.all?
    end

    def call(stats:, counts:, now:, params:, seed: "")
      t = params.trigger
      return [] unless t.slots.positive?

      eligible = ->(key) { trigger?(key) && counts.fetch(key, 0) >= t.min_pool }
      seen = stats.select { |key, _| eligible.call(key) }
      open_ = seen.reject { |_, s| learned?(s, params) || s[:n] >= t.give_up_attempts }
      # Words worked on in the last sticky_days stay (the focus must not wander mid-learning); then the weakest ones, the most practised first.
      sticky_after = now - (t.sticky_days * 86_400)
      sticky, rest = open_.partition { |_, s| s[:last_at] >= sticky_after }
      in_progress = sticky.sort_by { |key, s| [ -s[:last_at].to_f, key ] }.map(&:first) +
                    rest.sort_by { |key, s| [ (s[:correct] + 1.0) / (s[:n] + 2), -s[:n], key ] }.map(&:first)
      refresh_after = t.refresh_days * 86_400
      refresh = seen.select { |_, s| (learned?(s, params) || s[:n] >= t.give_up_attempts) && now - s[:last_at] > refresh_after }
                    .sort_by { |key, s| [ s[:last_at].to_f, key ] }.map(&:first)
      fresh = counts.keys.select { |key| eligible.call(key) && !stats.key?(key) }.sort_by { |key| [ -counts[key], Zlib.crc32("#{seed}:#{key}") ] } # the most common words first

      (in_progress.first(t.focus_size) + refresh.first(1) + fresh).first(t.focus_size)
    end
  end
end
