# Renders every screen from Ui::Samples without services or database rows (docs: app/presenters/README.md).
# Routed only in development and test; the visual checks and the view tests use it.
module Dev
  class PreviewsController < ApplicationController
    skip_before_action :resolve_identity
    layout "application"

    def index
      @names = Ui::Previews.catalog.keys
    end

    def show
      template, ivars = Ui::Previews.catalog.fetch(params[:name]) { raise ActionController::RoutingError, "unknown preview" }
      ivars.each { |name, value| instance_variable_set("@#{name}", value) }
      render template: template
    end
  end
end
