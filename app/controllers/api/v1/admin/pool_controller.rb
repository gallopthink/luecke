module Api
  module V1
    module Admin
      class PoolController < Api::V1::BaseController
        before_action :require_admin!

        def show
          render json: Content::PoolSummary.call
        end
      end
    end
  end
end
