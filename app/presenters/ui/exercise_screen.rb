module Ui
  # The exercise page (GET /runden/:id/uebung, screen S2) and the Turbo Stream answer response (POST /runden/:id/antworten,
  # screens S3/S4). One object for both because the "answered" page is the same item plus its stored feedback.
  class ExerciseScreen < ViewModel
    attribute :round_id                         # "ses_..." (public id of the learning session)
    attribute :state, default: :ready           # :ready | :answered | :expired | :no_sentence
    attribute :item                             # Item JSON: { id: "itm_..", position: 3, of: 10, status: "served", exercise: Exercise JSON }
    attribute :feedback, default: nil           # Feedback JSON (openapi Feedback), required when state == :answered
    attribute :answer, default: ""              # prefilled text of the answer field (after a 422)
    attribute :error, default: nil              # String, German; "Bitte schreib eine Antwort." for AC-9
    attribute :client_attempt_id, default: nil  # UUID rendered once per served item; the view generates one when nil
    attribute :connection_error, default: false # true after a network failure: shows "Keine Verbindung."
    attribute :recap_path, default: nil         # String; used by state :expired

    def exercise = item[:exercise]
    def position = item[:position]
    def of = item[:of]
    def item_id = item[:id]
    def answered? = state == :answered
    def correct? = feedback.present? && feedback[:correct]
    def last? = feedback.present? && (feedback[:session_complete] || feedback.dig(:progress, :answered).to_i >= of.to_i)
    def given = feedback&.dig(:answer, :given)

    # A sentence the learner answered wrong in an earlier round, brought back by Learning::RetryQueue.
    def again?
      return @again if defined?(@again)

      si = item_id && SessionItem.find_by(public_id: item_id)
      @again = si ? Learning::RetryQueue.retry?(si.user, si.exercise_id, before: si.learning_session.created_at) : false
    end
  end
end
