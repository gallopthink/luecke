module Ui
  # GET / (screen S1). Built by HomeController from the current user (or nothing for a first-time visitor).
  class HomeScreen < ViewModel
    attribute :actor, default: :visitor        # :visitor (no cookie yet), :guest or :registered
    attribute :points_total, default: 0        # Integer, users.points_total
    attribute :level, default: nil             # "A1".."C2" or nil until the placement is reliable (AC-12)
    attribute :open_round, default: nil        # nil or { id: "ses_...", answered: 6, size: 10 } (round resumable for 7 days)
    attribute :rounds_completed, default: 0    # Integer
    attribute :strengths_enabled, default: true

    # Which single banner shows under the button: nil, :save_progress (guests after >= 1 round),
    # :install (registered users after >= 1 round; the Stimulus install controller reveals it only where installable).
    def banner
      return nil if rounds_completed.to_i < 1 || open_round
      actor == :registered ? :install : (actor == :guest ? :save_progress : nil)
    end

    def new_visitor? = actor == :visitor || (points_total.to_i.zero? && rounds_completed.to_i.zero? && open_round.nil?)

    def self.for(user, open_round: nil, rounds_completed: 0, strengths_enabled: true)
      return new(open_round: nil, strengths_enabled: strengths_enabled) if user.nil?

      new(actor: user.registered? ? :registered : :guest, points_total: user.points_total.to_i,
          level: user.public_level_estimate, open_round: open_round, rounds_completed: rounds_completed,
          strengths_enabled: strengths_enabled)
    end
  end
end
