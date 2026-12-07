class RecapsController < ApplicationController
  before_action :require_user!

  def show
    session = Learning::Play.session!(current_user, params[:id])
    return redirect_to(round_exercise_path(session.public_id), status: :see_other) if session.in_progress?

    # the first reliable level is the starting point, not a level-up
    current_user.update!(celebrated_level: current_user.public_level_estimate) if current_user.celebrated_level.nil? && current_user.public_level_estimate

    recap = Learning::Play.recap(session)
    code = session.plan.is_a?(Hash) && session.plan["turbo"]
    @turbo = code && Learning::Turbo.title(code)
    @screen = Ui::RecapScreen.new(recap: recap, actor: current_user.registered? ? :registered : :guest,
                                  rounds_completed: current_user.learning_sessions.completed.count, strengths_enabled: helpers.strengths_enabled?, level_up: current_user.level_up_pending?,
                                  progress: Learning::RecapProgress.call(current_user, session, improved: recap[:improved]))
  end
end
