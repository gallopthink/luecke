module Api
  module V1
    # Rows 20-21: answering an item and reporting its sentence. Items are looked up through the caller's own session items
    # (a foreign id is a 404).
    class ItemsController < BaseController
      def answer
        item = Learning::Play.item!(current_user, params[:item_id])
        text = params[:answer]
        raise AppError.new("empty_answer") unless text.is_a?(String)

        result = Learning::Play.answer(item: item, answer: text, client_attempt_id: params[:client_attempt_id], time_ms: params[:time_ms])
        render json: FeedbackPresenter.for_result(result)
      end

      def report
        item = Learning::Play.item!(current_user, params[:item_id])
        result = Reports::Create.call(user: current_user, exercise: item.exercise, category: params[:category].to_s, note: params[:note], session_item: item)
        replacement = Reports::Replacement.for(result, user: current_user)
        render json: Reports::Replacement.body(result, replacement), status: result.created? ? :created : :ok
      end
    end
  end
end
