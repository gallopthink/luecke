# Celebration page shown once after a round when the learner reaches a new CEFR level.
class LevelUpsController < ApplicationController
  before_action :require_user!

  def show
    return redirect_to(root_path) unless current_user.level_up_pending?

    @level = current_user.public_level_estimate
    @path = Learning::LevelPath.call(current_user)
    # shown once, but only when really shown: Turbo preloads a link on hover (header X-Sec-Purpose: prefetch), and that preload used to
    # mark the level as celebrated, so the real click then found nothing to show
    current_user.update!(celebrated_level: @level) unless request.headers["X-Sec-Purpose"].to_s.include?("prefetch")
  end
end
