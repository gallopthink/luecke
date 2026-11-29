module Learning
  # The one entry point of the HTML controllers (Turbo) and the /api/v1 controllers for playing a round (docs/api-contract.md
  # section 1, rows 15-20). It wires Learning::Session to the content engine (Content::Exercises: grader and feedback builder),
  # so both channels grade, explain and score identically.
  module Play
    MAX_ANSWER_LENGTH = 200
    # NUL and the other control characters (tab, newline and carriage return are plain whitespace and normalised away).
    CONTROL_CHARS = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F]/
    ATTEMPT_ID = /\A[0-9A-Za-z-]{8,64}\z/

    module_function

    # Scoped lookups: a foreign or unknown id is a 404, never a 403 (docs/api-contract.md section 3).
    def session!(user, public_id)
      user.learning_sessions.find_by(public_id: public_id.to_s) or raise AppError.new("not_found")
    end

    def item!(user, public_id)
      user.session_items.find_by(public_id: public_id.to_s) or raise AppError.new("not_found")
    end

    def start(user, abandon_current: false)
      Session.start(user, abandon_current: abandon_current)
    end

    def current(user) = Session.current(user)

    # The item the learner is looking at: the unanswered one, else nil (the next one is bound by next_item).
    def open_item(session)
      session.session_items.status_served.order(:position).last
    end

    # What the exercise page shows: the unanswered item, else the last answered one (with its stored feedback).
    def visible_item(session)
      open_item(session) || session.session_items.status_answered.order(:position).last
    end

    def next_item(session) = Session.next_item(session)

    # Grades and records one answer. Returns the RecordAttempt::Result. A whole-sentence input (nothing recorded) and a bad
    # idempotency key become field errors on `answer` / `client_attempt_id`, like a blank answer (422).
    def answer(item:, answer:, client_attempt_id:, time_ms: nil)
      raise AppError.new("empty_answer") unless answer.is_a?(String) # arrays/hashes from crafted params are never an answer

      text = answer
      raise AppError.new("empty_answer") if text.strip.empty?
      raise AppError.validation({ answer: [ I18n.t("errors.answer.invalid_chars") ] }, codes: { answer: [ "invalid" ] }) if !text.valid_encoding? || text.match?(CONTROL_CHARS)
      raise AppError.validation({ answer: [ I18n.t("errors.messages.too_long", count: MAX_ANSWER_LENGTH) ] }, codes: { answer: [ "too_long" ] }) if text.length > MAX_ANSWER_LENGTH

      attempt_id = client_attempt_id.to_s
      raise AppError.validation({ client_attempt_id: [ I18n.t("errors.messages.invalid") ] }, codes: { client_attempt_id: [ "invalid" ] }) unless attempt_id.match?(ATTEMPT_ID)

      result = Session.submit(item: item, answer: text, client_attempt_id: attempt_id, time_ms: time_ms.presence && Integer(time_ms, exception: false),
                              grader: Content::Exercises.grader, feedback_builder: Content::Exercises.method(:feedback))
      if result.attempt.nil?
        hint = result.feedback["hint"]
        message = hint.is_a?(Hash) ? (hint["text"] || hint[:text]) : I18n.t("errors.api.empty_answer")
        raise AppError.validation({ answer: [ message ] }, codes: { answer: [ "format" ] })
      end
      result
    end

    def recap(session) = Session.recap(session)
  end
end
