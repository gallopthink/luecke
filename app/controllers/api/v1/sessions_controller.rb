module Api
  module V1
    # Rows 15-19 of docs/api-contract.md section 1; the HTML twin is RoundsController / RecapsController (same Learning::Play).
    class SessionsController < BaseController
      def create
        started = Learning::Play.start(current_user, abandon_current: params[:abandon_current] == true)
        render json: SessionWithItemPresenter.call(started.session, started.item), status: :created
      end

      def current
        session = Learning::Play.current(current_user)
        return head :no_content unless session

        render json: SessionWithItemPresenter.call(session, Learning::Play.open_item(session))
      end

      def show
        render json: { session: SessionPresenter.call(find_session) }
      end

      def next_item
        session = find_session
        item = Learning::Play.next_item(session)
        render json: SessionWithItemPresenter.call(session.reload, item)
      end

      def recap
        render json: Learning::Play.recap(find_session)
      end

      private

      def find_session = Learning::Play.session!(current_user, params[:session_id])
    end
  end
end
