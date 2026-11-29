module Admin
  # PATCH /admin/users/{id} (AC-72): an admin renames or locks a display name; open name reports of that user are resolved.
  # The user's own `name_locked` rule (Accounts::DisplayName.set) does not apply to the admin.
  module Users
    module_function

    # display_name: String (rename), nil with clear_name: true (remove the name), or omitted. name_locked: true/false/nil (unchanged).
    # An update that changes nothing dismisses the reports as `name_ok`.
    def update(admin:, user:, display_name: :keep, name_locked: nil, now: Time.current)
      changed_name = false
      ::User.transaction do
        if display_name != :keep
          if display_name.nil?
            changed_name = user.display_name.present?
            user.update!(display_name: nil, display_name_key: nil)
          else
            checked = Accounts::DisplayName.check(display_name, user: user)
            raise Accounts::DisplayName.validation_error(checked.codes) unless checked.valid?

            changed_name = checked.name != user.display_name
            user.update!(display_name: checked.name, display_name_key: checked.key)
          end
        end
        changed_lock = !name_locked.nil? && name_locked != user.name_locked?
        user.update!(name_locked: name_locked) if changed_lock
        resolve_reports(user, admin, changed_name ? "name_renamed" : (changed_lock && name_locked ? "name_locked" : "name_ok"), now)
      end
      user
    rescue ActiveRecord::RecordNotUnique
      raise Accounts::DisplayName.validation_error([ "taken" ])
    end

    def resolve_reports(user, admin, resolution, now)
      ::ErrorReport.where(kind: "name", reported_user_id: user.id, status: "open")
                   .update_all(status: "resolved", resolution: resolution, reviewed_by_id: admin.id, reviewed_at: now, updated_at: now)
    end
  end
end
