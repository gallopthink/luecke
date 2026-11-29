class StrengthsController < ApplicationController
  before_action :require_user!

  def show
    Learning::ProgressSnapshotter.take!(current_user)
    @range = params[:zeitraum] == "monat" ? "monat" : "woche"
    days = @range == "monat" ? 30 : 7
    base = Learning::ProgressSnapshotter.baseline(current_user, days: days)
    map = Learning::MasteryMap.call(current_user, baseline: base&.mastery)
    states = Learning::MasteryStore.load(current_user)
    trend = Learning::ProgressSnapshotter.retained_trend(current_user, days: days, states: states)
    now = trend.last&.last || current_user.level_score.to_f
    was = base ? Learning::ProgressSnapshotter.retained_score(base, states: states) : nil
    @screen = Ui::MasteryScreen.new(level: current_user.public_level_estimate, topics: map[:topics], path: Learning::LevelPath.call(current_user),
                                    trend: trend, range: @range, since: base && { days: (Date.current - base.day).to_i, from: was, to: now, score_delta: (now - was).round(2) })
  end
end
