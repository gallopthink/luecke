# "Fehler melden": the sheet (GET) and the submission (POST) for a sentence (kind sentence, item itm_...) or a display name
# (kind name, user usr_...). Both go through Reports::* like POST /items/{id}/report and POST /users/{id}/report.
class ReportsController < ApplicationController
  before_action :require_user!

  def new
    @screen = if name_report?
      target = reportable_user(params[:name])
      Ui::ReportScreen.new(kind: :name, user_id: target.public_id, user_name: target.display_name, cancel_path: back_to_board)
    else
      item = Learning::Play.item!(current_user, params[:satz])
      Ui::ReportScreen.new(kind: :sentence, item_id: item.public_id, round_id: item.learning_session.public_id, cancel_path: exercise_path(item))
    end
  end

  def create
    name_report? ? create_name_report : create_sentence_report
  rescue AppError => e
    raise unless e.code == "validation_failed"

    rerender_form(e)
  end

  private

  def name_report? = (params[:kind] == "name" || params[:name].present?) && params[:kind] != "sentence"

  def create_sentence_report
    item = Learning::Play.item!(current_user, params[:item])
    result = Reports::Create.call(user: current_user, exercise: item.exercise, category: params[:category].to_s, note: params[:note], session_item: item)
    replacement = Reports::Replacement.for(result, user: current_user)
    state = if !result.hidden_for_you? then :cap_reached
    elsif item.reload.status_answered? then :sent_answered
    else :sent
    end
    @screen = Ui::ReportScreen.new(kind: :sentence, state: state, round_id: item.learning_session.public_id, item_id: item.public_id,
                                   cancel_path: exercise_path(item), replacement: replacement, message: I18n.t("api.messages.report_sentence"))
    @exercise_screen = replacement_screen(replacement)
    render_result
  end

  def create_name_report
    target = reportable_user(params[:user_id].presence || params[:name])
    Reports::CreateNameReport.call(user: current_user, target_public_id: target.public_id, category: params[:category].to_s, note: params[:note])
    @screen = Ui::ReportScreen.new(kind: :name, state: :sent, user_id: target.public_id, user_name: target.display_name, cancel_path: back_to_board,
                                   message: I18n.t("api.messages.report_name"))
    render_result
  end

  def render_result
    respond_to do |format|
      format.turbo_stream { render :create }
      format.html { render :create }
    end
  end

  def rerender_form(error)
    fields = error.details&.dig(:fields).to_h
    message = fields.key?("category") ? t("ui.report.choose") : error_messages(error).first
    kind = name_report? ? :name : :sentence
    @screen = Ui::ReportScreen.new(kind: kind, item_id: params[:item], user_id: params[:user_id], category: params[:category], note: params[:note].to_s,
                                   error: message, cancel_path: kind == :name ? back_to_board : (exercise_path(Learning::Play.item!(current_user, params[:item])) if params[:item].present?) || root_path)
    render :new, status: :unprocessable_entity, formats: :html
  end

  def reportable_user(public_id)
    user = User.find_by(public_id: public_id.to_s)
    raise AppError.new("not_found") if user.nil? || user.display_name.blank? || user.merged_into_id

    user
  end

  def exercise_path(item) = round_exercise_path(item.learning_session.public_id)

  def back_to_board = leaderboard_path

  # The Turbo response also swaps in the replacement sentence of an unanswered item (AC-60).
  def replacement_screen(replacement)
    return nil unless replacement&.dig(:item)

    Ui::ExerciseScreen.new(round_id: replacement[:session][:id], state: :ready, item: replacement[:item])
  end
end
