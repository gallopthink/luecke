module Admin
  class PoolController < ApplicationController
    before_action :require_admin!

    def show
      @screen = Ui::AdminScreen.new(section: :pool, pool: Content::PoolSummary.call)
    end
  end
end
