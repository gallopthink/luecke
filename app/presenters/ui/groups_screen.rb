module Ui
  # GET /gruppen (index: my groups + create + join), GET /gruppen/:id (board, created, manage), GET /g/:code (invite).
  class GroupsScreen < ViewModel
    attribute :mode, default: :index                # :index | :board | :created | :manage | :invite | :invite_invalid
    attribute :groups, default: -> { [] }           # index: Group JSON list [{ id, name, member_count, role }]
    attribute :group, default: nil                  # Group JSON (+ invite_code, invite_url, invite_expires_at for members)
    attribute :board, default: nil                  # Leaderboard JSON (scope "group") for :board
    attribute :period, default: "week"
    attribute :members, default: -> { [] }         # manage: [{ user_id, name, role: "owner"|"member" }]
    attribute :needs_name, default: false           # actor has no display name yet: show the name step first
    attribute :name_value, default: ""
    attribute :name_error, default: nil
    attribute :create_value, default: ""            # group name typed into the create form
    attribute :create_error, default: nil
    attribute :join_value, default: ""
    attribute :join_error, default: nil             # "Dieser Einladungscode ist ungültig." / "Zu viele Versuche. Bitte warte kurz."
    attribute :invite_code, default: nil            # invite landing: the code from the URL
    attribute :guest, default: false                # shows "Speichere dein Konto, damit du die Gruppe nicht verlierst."
    attribute :flash_status, default: nil           # :new_code | :removed (+ removed_name)
    attribute :removed_name, default: nil

    def owner? = group.present? && group[:role] == "owner"
    def period_param(value) = value == "week" ? "woche" : "gesamt"
    def me_outside_list? = board.present? && board[:me].present? && board[:entries].none? { |e| e[:is_me] }
  end
end
