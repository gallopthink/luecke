class HomeController < ApplicationController
  OPEN_ROUND_DAYS = 7

  # Start screen. Reads only; a first-time visitor has no identity and none is created here (AC-39).
  def show
    @screen = Ui::HomeScreen.for(current_user, open_round: open_round, rounds_completed: rounds_completed,
                                 strengths_enabled: helpers.strengths_enabled?)
  end

  private

  def open_round
    return unless current_user

    session = current_user.learning_sessions.in_progress.where("COALESCE(last_activity_at, started_at, created_at) > ?", OPEN_ROUND_DAYS.days.ago).first
    return unless session && session.answered_count.positive?

    { id: session.public_id, answered: session.answered_count, size: session.size }
  end

  def rounds_completed
    current_user ? current_user.learning_sessions.completed.count : 0
  end
end
