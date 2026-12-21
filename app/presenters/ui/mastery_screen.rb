module Ui
  # GET /staerken (screen S6). `topics` is MasteryMap.topics (weakest first, set by the server).
  class MasteryScreen < ViewModel
    attribute :level, default: nil                  # "A2" or nil (Progress.level_estimate; nil until reliable)
    attribute :topics, default: -> { [] }           # [{ id, title, state: new|weak|mid|good|secure, level: 0..4, rule_contexts: [{ code, title, cefr, state, level, attempts, correct, due }] }]

    attribute :path, default: nil                   # Learning::LevelPath.call: next level, progress 0..1, attempts_needed, focus rule-contexts, blockers
    attribute :trend, default: -> { [] }            # [[Date, level_score]] oldest first
    attribute :range, default: "woche"               # "woche" | "monat": the period of the trend chart and the since-line
    attribute :since, default: nil                  # { days:, score_delta: } against the baseline snapshot; nil without an earlier day

    STATES = %w[weak mid good secure new].freeze

    VISIBLE_TOPICS = 8 # on a phone the list stops here; the rest sits behind "Mehr Themen"

    # Topics where the learner has practised at least one rule-context, weakest first (the order MasteryMap delivers).
    def practised_topics = topics.select { |topic| practised?(topic) }
    # Topics never touched: shown apart under "Neu", never among the weaknesses (N-3).
    def new_topics = topics.reject { |topic| practised?(topic) }
    def visible_topics = practised_topics.first(VISIBLE_TOPICS)
    def more_topics = practised_topics.drop(VISIBLE_TOPICS)

    def practised_rcs(topic) = topic[:rule_contexts].select { |rc| rc[:attempts].to_i.positive? }
    def new_rcs(topic) = topic[:rule_contexts].reject { |rc| rc[:attempts].to_i.positive? }

    def practised?(topic) = practised_rcs(topic).any?

    def path? = path.present? && !path[:done]
    def path_percent = ((path[:progress].to_f * 100).round)
    def chart? = trend.size >= 2

    LEVEL_NAMES = %w[A1 A2 B1 B2 C1 C2].freeze

    # Where a level score stands in plain words: [level reached or nil, percent of the way to the next level]. Score 2.4 = A2 reached, 40 % on the way to B1.
    def self.position(score)
      s = score.to_f.clamp(0.0, 5.0)
      k = s.floor
      [ (LEVEL_NAMES[k - 1] if k >= 1), ((s - k) * 100).round ]
    end

    def position_text(score)
      level, pct = self.class.position(score)
      level ? "#{level} · #{pct} %" : "#{pct} % bis A1"
    end

    # Chart geometry (viewBox 0 0 300 120, plot area x 40..290, y 8..92). The y range hugs the data (at least half a level) so a day-to-day
    # move is visible; grid lines every quarter level, named at the level lines (A1, A2, ...) and in percent in between.
    def chart
      scores = trend.map(&:last)
      lo = [ (scores.min - 0.1).floor(1), 0.0 ].max
      hi = [ (scores.max + 0.1).ceil(1), lo + 0.5 ].max
      y = ->(score) { 92 - ((score - lo) / (hi - lo) * 84) }
      days = trend.map { |d, _| d }
      span = [ (days.last - days.first).to_i, 1 ].max
      points = trend.map { |d, score| [ (40 + ((d - days.first).to_i.to_f / span * 250)).round(1), y.call(score).round(1) ] }
      lines = []
      step = 0.25
      v = (lo / step).ceil * step
      while v <= hi + 1e-9
        k = v.floor
        label = (v - k).abs < 1e-9 ? (LEVEL_NAMES[k - 1] || "") : "#{((v - k) * 100).round} %"
        lines << [ y.call(v).round(1), label, (v - k).abs < 1e-9 ]
        v += step
      end
      { points: points, lines: lines, from: days.first, to: days.last }
    end

    def empty? = topics.none? { |topic| topic[:rule_contexts].any? { |rc| rc[:attempts].to_i.positive? } }
    # The topic list opens its first (weakest) practised topic.
    def open_topic_id = practised_topics.first&.dig(:id)
  end
end
