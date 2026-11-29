module Ui
  # GET /regeln/:slug (screen S7) and GET /regeln (index).
  class RuleCardScreen < ViewModel
    attribute :card, default: nil                   # RuleCard JSON: { id, title, rc_codes, reviewed, url, variant: { cefr_min, rule, table: {headers, rows}|nil, examples: ["... **bold** ..."], mistake, hook } }
    attribute :cards, default: -> { [] }            # index: [{ id, title, cefr, url }]
    attribute :back_path, default: nil              # String or nil; the "Zurück" link (rule cards open from feedback and recap)
    attribute :practice, default: true              # shows the "Üben" button
  end
end
