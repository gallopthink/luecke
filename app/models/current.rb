# Per-request identity (set by Authentication::Resolver through the controllers' authentication concerns).
class Current < ActiveSupport::CurrentAttributes
  attribute :user, :auth_source, :auth_token, :auth_error, :request_id
end
