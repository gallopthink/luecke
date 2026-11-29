module Groups
  # Create a friends group; the creator becomes its owner and first member (AC-53). Needs a display name.
  class Create
    def self.call(...) = new.call(...)

    def call(user:, name:, at: Time.current, params: Learning::Config.params)
      raise AppError.new("display_name_required") if user.display_name.blank?

      clean = name.to_s.squish
      raise AppError.validation({ name: [ I18n.t("errors.groups.name_invalid") ] }, codes: { name: [ "invalid" ] }) unless clean.length.between?(1, 40)

      FriendGroup.transaction do
        group = FriendGroup.create!(name: clean, owner: user, invite_code: Invite.fresh_code, invite_expires_at: at + Invite.ttl(params))
        GroupMembership.create!(friend_group: group, user: user, role: "owner", joined_at: at)
        group
      end
    rescue ActiveRecord::RecordInvalid => e
      raise AppError.from_record(e.record)
    end
  end
end
