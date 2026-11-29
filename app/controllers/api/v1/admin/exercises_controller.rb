module Api
  module V1
    module Admin
      class ExercisesController < Api::V1::BaseController
        before_action :require_admin!
        before_action :load_exercise

        def show
          render json: { exercise: AdminExercisePresenter.call(@exercise) }
        end

        def approve
          decide { Reports::Review.approve!(@exercise, admin: current_user, note: review_note) }
        end

        def reject
          decide { Reports::Review.reject!(@exercise, admin: current_user, note: review_note) }
        end

        private

        def load_exercise
          @exercise = ::Exercise.find_by(public_id: params[:exercise_id].to_s) or raise AppError.new("not_found")
        end

        # Only a quarantined (flagged) sentence can be decided; a second decision gets 409.
        def decide
          raise AppError.new("not_flagged") unless @exercise.status_flagged?

          yield
          render json: { exercise: AdminExercisePresenter.call(@exercise.reload) }
        end

        def review_note
          note = params[:review_note]
          return nil if note.blank?
          raise AppError.validation({ review_note: [ I18n.t("errors.messages.too_long", count: 500) ] }) if note.to_s.length > 500

          note.to_s
        end
      end
    end
  end
end
