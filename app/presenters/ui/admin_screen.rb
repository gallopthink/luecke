module Ui
  # The admin pages (screen S21). Plain by design: cards instead of tables, consequences written next to the buttons.
  class AdminScreen < ViewModel
    attribute :section, default: :reports           # :reports | :exercise | :names | :rule_cards | :pool | :runs
    attribute :entries, default: -> { [] }          # reports: [ReviewEntry JSON] (kind "sentence": exercise AdminExercise + reports[]; kind "name": user + reports[])
    attribute :exercise, default: nil               # exercise: AdminExercise JSON (answers shown here only)
    attribute :reports, default: -> { [] }          # exercise detail: [{ category, reporter_kind: "guest"|"user", counted: bool, note }]
    attribute :rule_cards, default: -> { [] }       # [{ id, title, reviewed, rc_codes }]
    attribute :unreviewed_count, default: 0
    attribute :pool, default: nil                   # { rule_contexts: [{ rc_code, active, flagged, retired }], budget: Budget JSON }
    attribute :runs, default: -> { [] }             # [GenerationRun JSON]
    attribute :conflict, default: false             # 409 "Das hat schon jemand entschieden."

    SECTIONS = %i[reports names rule_cards pool runs].freeze
  end
end
