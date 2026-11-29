module Ui
  # GET /fehler-melden (sheet for a sentence or a display name) and the result of POST /fehler-meldungen (screen S14).
  class ReportScreen < ViewModel
    attribute :kind, default: :sentence          # :sentence | :name
    attribute :state, default: :form             # :form | :sent | :sent_answered | :cap_reached | :rate_limited
    attribute :round_id, default: nil            # "ses_..." (to continue with POST /runden/:id/weiter after an answered item was reported)
    attribute :item_id, default: nil             # "itm_..." (sentence reports)
    attribute :user_id, default: nil             # "usr_..." (name reports)
    attribute :user_name, default: nil           # shown in the name report sheet
    attribute :category, default: nil            # selected value, API enum
    attribute :note, default: ""                 # String, max 500
    attribute :error, default: nil               # String ("Bitte wähle, was falsch ist.")
    attribute :cancel_path, default: "/"         # where "Abbrechen" and the no-JS page lead back to
    attribute :replacement, default: nil         # SessionWithItem JSON when the reported item was unanswered
    attribute :message, default: nil             # German confirmation from the API (ReportResult.message)

    SENTENCE_CATEGORIES = %w[wrong_answer unnatural ambiguous other].freeze
    NAME_CATEGORIES = %w[inappropriate impersonation other].freeze

    def categories = kind == :name ? NAME_CATEGORIES : SENTENCE_CATEGORIES
  end
end
