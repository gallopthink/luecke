module Admin
  class GenerationRunsController < ApplicationController
    before_action :require_admin!

    def index
      runs, = Content::RunsPage.call(limit: 50)
      @screen = Ui::AdminScreen.new(section: :runs, runs: runs.map { |r| GenerationRunPresenter.call(r) })
    end
  end
end
