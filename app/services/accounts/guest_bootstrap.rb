module Accounts
  # Every visitor is a users row. Creates a guest and its guest token (docs/02-architecture.md ADR-4).
  # Called lazily at the first state-changing click (POST /runden) or by POST /auth/guest; never by GET.
  class GuestBootstrap
    Result = Data.define(:user, :issued)

    def self.call(...) = new.call(...)

    def call(client: "web", user_agent: nil, at: Time.current)
      User.transaction do
        user = User.create!(kind: "guest", last_seen_at: at)
        Result.new(user: user, issued: TokenIssuer.issue(user, purpose: "guest", client: client, user_agent: user_agent, at: at))
      end
    end
  end
end
