# Ranglisten: Alle / Themen / Freunde (the last tab is the groups page). Needs neither identity nor name: without a name the page
# shows the board plus the name prompt (AC-46); the prompt's PATCH /konto/name creates the guest (GET creates nothing, AC-39).
class LeaderboardsController < ApplicationController
  PERIODS = { "woche" => "week", "gesamt" => "all" }.freeze

  def show
    board = query(scope: "global")
    @screen = Ui::BoardScreen.new(tab: :all, board: board.to_h, period: period, title: t("ui.leaderboard.tab_all"), base_path: leaderboard_path,
                                  **name_prompt(board))
  end

  def topics
    @screen = Ui::BoardScreen.new(tab: :topics, topics: board_topics, period: period, base_path: leaderboard_topics_path,
                                  **name_prompt(Struct.new(:needs_display_name).new(viewer.display_name.blank?)))
  end

  def topic
    entry = board_topics.find { |t| t[:id] == params[:slug] } or raise AppError.new("not_found")
    board = query(scope: "topic", topic: entry[:id])
    @screen = Ui::BoardScreen.new(tab: :topics, board: board.to_h, topics: board_topics, topic: entry[:id], period: period, title: entry[:title],
                                  base_path: leaderboard_topic_path(entry[:id]), **name_prompt(board))
  end

  private

  # Visitors without an identity read the board as an unsaved, nameless user: no row of theirs, name prompt shown.
  def viewer = @viewer ||= current_user || User.new

  def query(scope:, topic: nil)
    Leaderboards::Query.call(user: viewer, scope: scope, period: period, topic: topic)
  end

  def period = PERIODS.fetch(params[:zeitraum].to_s, "week")

  def board_topics
    TopicPresenter.list.select { |t| t[:board] }.map { |t| t.slice(:id, :title) }
  end

  def name_prompt(board)
    { name_prompt: board.needs_display_name, name_value: flash[:name_value].to_s, name_error: flash[:name_error] }
  end
end
