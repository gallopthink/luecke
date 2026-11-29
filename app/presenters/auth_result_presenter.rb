# JSON shape of components/schemas/AuthResult.
class AuthResultPresenter
  def self.call(user:, raw_token:, expires_at:, merged: nil, merge_pending: nil)
    {
      user: UserPresenter.call(user),
      token: raw_token,
      token_type: "Bearer",
      expires_at: expires_at.utc.iso8601,
      merged: merged&.to_h,
      merge_pending: merge_pending
    }
  end
end
