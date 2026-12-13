# GET /analyse: the learner's error and progress dashboard (Learning::Dashboard).
class AnalysesController < ApplicationController
  before_action :require_user!

  def show
    @data = Learning::Dashboard.call(current_user)
  end
end
