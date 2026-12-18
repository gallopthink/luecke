# POST /runden/:id/antworten: grade and record an answer; Turbo Stream response (filled sentence + feedback panel).
class AnswersController < ApplicationController
  before_action :require_user!

  def create
    item = Learning::Play.item!(current_user, params[:item])
    raise AppError.new("not_found") unless item.learning_session.public_id == params[:id]

    result = Learning::Play.answer(item: item, answer: params[:answer], client_attempt_id: params[:client_attempt_id])
    # Gender or a dropped ending? The gender card comes BEFORE the correction, which would give the answer away (owner, 2026-12-07:
    # "the flow is: failure, quick MC, then the correction of the original mistake"). Back on the round page the correction is shown.
    if (probe = Learning::GenderProbe.pending(current_user)) && probe.cards.first["return_to"].blank?
      probe.update!(cards: probe.cards.map { |c| c.merge("return_to" => round_exercise_path(params[:id], korrektur: 1)) })
      return redirect_to(word_drill_path(probe.public_id), status: :see_other)
    end
    @screen = Ui::ExerciseScreen.new(round_id: params[:id], state: :answered, item: ItemPresenter.call(result.item.reload),
                                     feedback: FeedbackPresenter.for_result(result))
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to round_exercise_path(params[:id]), status: :see_other }
    end
  rescue AppError => e
    case e.code
    when "empty_answer", "validation_failed" then rerender_form(item, e)
    when "already_answered", "session_completed", "not_found" then redirect_to round_exercise_path(params[:id]), status: :see_other
    else raise
    end
  end

  private

  # Blank (AC-9) or whole-sentence input: nothing was recorded; the same form comes back with the German hint.
  def rerender_form(item, error)
    raise error unless item

    message = error_messages(error).first
    @screen = Ui::ExerciseScreen.new(round_id: params[:id], state: :ready, item: ItemPresenter.call(item), answer: (params[:answer] if params[:answer].is_a?(String)).to_s.scrub,
                                     error: message, client_attempt_id: params[:client_attempt_id].presence)
    render "rounds/exercise", status: :unprocessable_entity, formats: :html
  end
end
