module Api
  module V1
    # Serves docs/openapi.yaml, the contract's source of truth.
    class OpenapiController < BaseController
      skip_before_action :authenticate_user!

      def show
        response.set_header("Cache-Control", "public, max-age=300")
        send_file Rails.root.join("docs/openapi.yaml"), type: "application/yaml", disposition: "inline"
      end
    end
  end
end
