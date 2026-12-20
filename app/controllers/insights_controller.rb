# GET /so-entscheidet-luecke: every time rule of the engine and where the learner stands on each rule (Learning::Insight).
class InsightsController < ApplicationController
  before_action :require_user!

  def show
    @data = Learning::Insight.call(current_user)
  end
end
