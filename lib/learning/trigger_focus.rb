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
    # Contrast partner of a word: same kind of slot, the OTHER case. When a focus word was just missed, its partner joins the focus, so the
    # round puts "durch den Wald" next to "aus dem Wald", "ich lade dich ein" next to "ich helfe dir" (the learner's most frequent error is
    # swapping Dativ and Akkusativ, so the decision has to be practised as a contrast, not word by word).
    CONTRAST = {
      "prep:durch" => "prep:aus", "prep:für" => "prep:mit", "prep:um" => "prep:bei", "prep:gegen" => "prep:zu", "prep:ohne" => "prep:mit",
      "prep:aus" => "prep:durch", "prep:mit" => "prep:ohne", "prep:nach" => "prep:für", "prep:bei" => "prep:um", "prep:zu" => "prep:gegen",
      "prep:von" => "prep:für", "prep:seit" => "prep:durch", "prep:gegenüber" => "prep:gegen",
      "verb:helfen" => "verb:unterstützen", "verb:unterstützen" => "verb:helfen", "verb:einladen" => "verb:gratulieren",
      "verb:gratulieren" => "verb:einladen", "verb:besuchen" => "verb:begegnen", "verb:begegnen" => "verb:besuchen",
      "verb:fragen" => "verb:antworten", "verb:antworten" => "verb:fragen", "verb:begleiten" => "verb:folgen", "verb:folgen" => "verb:begleiten",
      "verb:brauchen" => "verb:fehlen", "verb:fehlen" => "verb:brauchen", "verb:hören" => "verb:zuhören", "verb:zuhören" => "verb:hören",
      "verb:mögen" => "verb:gefallen", "verb:gefallen" => "verb:mögen", "verb:anrufen" => "verb:schreiben", "verb:danken" => "verb:loben",
      "verb:loben" => "verb:danken", "verb:vertrauen" => "verb:kennen", "verb:kennen" => "verb:vertrauen", "verb:sehen" => "verb:zusehen"
    }.freeze
    EXTRA = 2 # contrast partners on top of focus_size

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

      focus = (in_progress.first(t.focus_size) + refresh.first(1) + fresh).first(t.focus_size)
      partners = focus.filter_map do |key|
        missed = Array(stats.dig(key, :recent)).first(3).include?(false)
        partner = CONTRAST[key]
        partner if missed && partner && !focus.include?(partner) && trigger?(partner) && counts.fetch(partner, 0) >= t.min_pool
      end
      focus + partners.uniq.first(EXTRA)
    end
  end
end
