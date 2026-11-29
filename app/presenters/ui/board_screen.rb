module Ui
  # GET /rangliste, /rangliste/themen[/:slug] (screen S8): scope tabs, period toggle, topic pills, board table,
  # name prompt.
  class BoardScreen < ViewModel
    attribute :tab, default: :all                   # :all | :topics | :friends
    attribute :board, default: nil                  # Leaderboard JSON (openapi Leaderboard) or nil while a topic is still to be chosen
    attribute :period, default: "week"              # "week" | "all"
    attribute :topics, default: nil                 # [{ id, title }] for the pills (tab :topics)
    attribute :topic, default: nil                  # selected topic id
    attribute :title, default: nil                  # board label for the caption, e.g. "Alle", "Dativ", group name
    attribute :base_path, default: "/rangliste"     # path the period links append `?zeitraum=` to
    attribute :name_prompt, default: false          # show "Wähle einen Namen" (Leaderboard.needs_display_name)
    attribute :name_value, default: ""              # submitted name after an error
    attribute :name_error, default: nil             # German message for the failed name (taken / not_allowed / length / locked)
    attribute :loading, default: false              # skeleton state

    def entries = board ? board[:entries] : []
    def me = board && board[:me]
    def week? = period == "week"
    def empty? = board.present? && entries.empty? && me.blank?
    def me_outside_list? = me.present? && entries.none? { |e| e[:is_me] }
    def period_param(value) = value == "week" ? "woche" : "gesamt"
  end
end
