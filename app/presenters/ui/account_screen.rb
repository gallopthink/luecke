module Ui
  # GET /konto (screen S13), also used by the sign-up and merge pages for the "what carries over" line.
  class AccountScreen < ViewModel
    attribute :actor, default: :guest               # :guest | :registered
    attribute :email, default: nil                  # registered only
    attribute :display_name, default: nil
    attribute :name_locked, default: false
    attribute :admin, default: false                # shows the "Admin" entry (role admin only, AC-68)
    attribute :points_total, default: 0

    def registered? = actor == :registered

    def self.for(user)
      new(actor: user.registered? ? :registered : :guest, email: user.registered? ? user.email : nil,
          display_name: user.display_name, name_locked: user.name_locked?, admin: user.respond_to?(:admin?) && user.admin?,
          points_total: user.points_total.to_i)
    end
  end
end
