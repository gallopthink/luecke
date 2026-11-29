module Accounts
  # Revokes the token the request authenticated with. A guest who logs out loses that identity (by design).
  class Logout
    def self.call(token:, at: Time.current)
      token&.revoke!(at)
    end
  end
end
