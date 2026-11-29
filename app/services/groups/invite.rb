module Groups
  # Invite codes: 8 Crockford-base32 characters (no I, L, O, U), shown as XXXX-XXXX, accepted in any case with or
  # without the dash, valid for 30 days after creation or rotation (docs/02-architecture.md 13.7).
  module Invite
    module_function

    def display(code) = code.to_s.then { |c| "#{c[0, 4]}-#{c[4, 4]}" }

    def ttl(params = Learning::Config.params) = params.groups.invite_ttl_days.days

    def fresh_code
      loop do
        code = FriendGroup.generate_invite_code
        return code unless FriendGroup.exists?(invite_code: code)
      end
    end

    # Active group for a (user-typed) code, or AppError invalid_invite_code: unknown, archived and expired all look the same.
    def lookup!(raw, at: Time.current)
      code = FriendGroup.normalize_invite_code(raw)
      group = code.match?(/\A[0-9A-HJKMNP-TV-Z]{8}\z/) ? FriendGroup.find_by(invite_code: code) : nil
      raise AppError.new("invalid_invite_code") if group.nil? || group.archived_at || group.invite_expired?(at)

      group
    end
  end
end
