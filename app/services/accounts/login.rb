module Accounts
  # Login with merge-pending logic (docs/api-contract.md 2.7, ADR-4).
  #
  #   merge: nil  -> ask only if needed:  guest w/o progress = plain login; account w/o progress = silent merge;
  #                  BOTH have progress = login succeeds, NOTHING moves, `merge_pending` carries the numbers.
  #   merge: true -> merge now.   merge: false -> plain login, the guest row stays untouched (purged later).
  class Login
    Result = Data.define(:user, :issued, :merged, :merge_pending, :guest) # guest: the still-valid guest while a merge is pending

    # Constant-time-ish defence against account enumeration: unknown emails still pay for one bcrypt compare.
    DUMMY_DIGEST = BCrypt::Password.create("dummy password", cost: ActiveModel::SecurePassword.min_cost ? BCrypt::Engine::MIN_COST : BCrypt::Engine.cost)

    def self.call(...) = new.call(...)

    def call(email:, password:, merge: nil, current_user: nil, client: "api", user_agent: nil, at: Time.current)
      identity = authenticate!(email, password.to_s)
      account = identity.user
      identity.update_columns(last_login_at: at)
      guest = mergeable_guest(current_user, account)

      merged = nil
      pending = nil
      pending_guest = nil
      if guest
        if merge == true
          merged = MergeGuest.call(guest: guest, account: account, at: at)
        elsif merge.nil? && guest.has_progress?
          if account.has_progress?
            pending = pending_counts(guest, account)
            pending_guest = guest
          else
            merged = MergeGuest.call(guest: guest, account: account, at: at)
          end
        end
      end

      issued = TokenIssuer.issue(account, purpose: "session", client: client, user_agent: user_agent, at: at)
      account.touch_last_seen!(at)
      Result.new(user: account.reload, issued: issued, merged: merged, merge_pending: pending, guest: pending_guest)
    end

    private

    def authenticate!(email, password)
      identity = Identity.find_by_email(email)
      acceptable = identity && password.bytesize <= Identity::PASSWORD_MAX_BYTES && identity.authenticate(password)
      unless acceptable
        BCrypt::Password.new(DUMMY_DIGEST).is_password?(password) unless identity
        raise AppError.new("invalid_credentials")
      end
      identity
    end

    def mergeable_guest(current_user, account)
      return nil unless current_user&.guest?
      return nil if current_user.id == account.id || current_user.merged_into_id

      current_user
    end

    def pending_counts(guest, account)
      { guest_points: guest.points_total, account_points: account.points_total,
        guest_attempts: guest.attempts_count, account_attempts: account.attempts_count }
    end
  end
end
