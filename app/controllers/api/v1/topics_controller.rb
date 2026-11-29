module Api
  module V1
    class TopicsController < BaseController
      skip_before_action :authenticate_user!

      def index
        topics = TopicPresenter.list
        return unless stale?(etag: topics.to_json, public: true)

        expires_in 5.minutes, public: true
        render json: { topics: topics }
      end
    end
  end
end
