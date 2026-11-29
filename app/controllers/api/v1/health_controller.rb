module Api
  module V1
    class HealthController < BaseController
      skip_before_action :authenticate_user!

      def show
        result = Health.check
        render json: { status: result.status, version: Rails.configuration.x.version, time: Time.current.utc.iso8601,
                       checks: result.checks }, status: result.http_status
      end
    end
  end
end
