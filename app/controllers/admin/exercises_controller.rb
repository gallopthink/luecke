module Admin
  # One reported sentence with its answer key, and the decision (approve / reject). A second decision is a 409 page.
  class ExercisesController < ApplicationController
    before_action :require_admin!
    before_action :load_exercise

    def show
      @screen = screen
    end

    def approve
      decide { Reports::Review.approve!(@exercise, admin: current_user) }
    end

    def reject
      decide { Reports::Review.reject!(@exercise, admin: current_user) }
    end

    private

    def load_exercise
      @exercise = ::Exercise.find_by(public_id: params[:id].to_s) or raise AppError.new("not_found")
    end

    def decide
      raise AppError.new("not_flagged") unless @exercise.status_flagged?

      yield
      redirect_to admin_reports_path, status: :see_other, notice: t("ui.admin.decided")
    rescue AppError => e
      raise unless e.code == "not_flagged"

      @screen = screen(conflict: true)
      render :show, status: :conflict
    end

    def screen(conflict: false)
      reports = ::ErrorReport.where(kind: "sentence", exercise_id: @exercise.id).order(:created_at).map do |r|
        { category: r.category, reporter_kind: r.reporter_registered? ? "user" : "guest", counted: r.counted, note: r.note }
      end
      Ui::AdminScreen.new(section: :exercise, exercise: AdminExercisePresenter.call(@exercise.reload), reports: reports, conflict: conflict)
    end
  end
end
