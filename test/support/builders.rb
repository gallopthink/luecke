# Small factories for rows the fixtures do not cover. Everything is built through plain ActiveRecord so schema
# constraints (checks, partial unique indexes, FKs) apply.
module Builders
  def create_guest(attempts: 0, points: 0, display_name: nil, last_seen_at: Time.current)
    User.create!(kind: "guest", attempts_count: attempts, correct_count: attempts, points_total: points,
                 display_name: display_name, display_name_key: display_name && Accounts::DisplayName.key_for(display_name),
                 last_seen_at: last_seen_at)
  end

  def create_registered(email: "user#{SecureRandom.hex(3)}@example.org", password: FixtureTokens::PASSWORD, display_name: nil, registered_at: 3.days.ago)
    user = User.create!(kind: "registered", registered_at: registered_at, last_seen_at: Time.current,
                        display_name: display_name, display_name_key: display_name && Accounts::DisplayName.key_for(display_name))
    Identity.create!(user: user, provider: "password", uid: Identity.normalize_email(email), email: email, password: password)
    user
  end

  def issue_token(user, purpose: user.guest? ? "guest" : "session")
    Accounts::TokenIssuer.issue(user, purpose: purpose)
  end

  # One answered item (session + item + attempt + rule-context outcome + points) for `user`.
  def create_attempt(user, exercise: exercises(:dat_1), correct: true, client_attempt_id: SecureRandom.uuid, points: correct ? 1 : 0, at: Time.current)
    session = user.learning_sessions.in_progress.first || LearningSession.create!(user: user, status: "in_progress", size: 10, started_at: at)
    position = session.session_items.count + 1
    item = SessionItem.create!(learning_session: session, user: user, exercise: exercise, rule_context: exercise.primary_rule_context,
                               position: position, slot_kind: "drill", chip_order: [ "x" ], status: "answered", served_at: at, answered_at: at)
    attempt = Attempt.create!(user: user, exercise: exercise, session_item: item, client_attempt_id: client_attempt_id,
                              verdict: correct ? "correct" : "incorrect", correct: correct, answered_at: at)
    AttemptRuleContext.create!(attempt: attempt, rule_context: exercise.primary_rule_context, correct: correct)
    if points.positive?
      event = PointsEvent.create!(user: user, attempt: attempt, points: points, base_points: points, band: 1, week_key: "2026-W42", occurred_at: at)
      PointsEventTopic.create!(points_event: event, user: user, grammar_topic: exercise.primary_rule_context.grammar_topic,
                               week_key: "2026-W42", points: points, occurred_at: at)
    end
    user.update!(attempts_count: user.attempts_count + 1, correct_count: user.correct_count + (correct ? 1 : 0), points_total: user.points_total + points)
    attempt
  end
end
