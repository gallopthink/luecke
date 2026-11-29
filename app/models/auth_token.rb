class AuthToken < ApplicationRecord
  GUEST_TTL = 400.days
  SESSION_TTL = 90.days
  RAW_PREFIX = "lk_"

  belongs_to :user

  enum :purpose, { guest: "guest", session: "session" }, prefix: true, validate: true

  validates :token_digest, presence: true, uniqueness: true, length: { is: 64 }
  validates :expires_at, presence: true
  validates :client, inclusion: { in: %w[web api native] }, allow_nil: true

  scope :active, ->(at = Time.current) { where(revoked_at: nil).where("expires_at > ?", at) }

  def self.digest(raw)
    Digest::SHA256.hexdigest(raw.to_s)
  end

  def self.find_active_by_raw(raw)
    return nil unless raw.is_a?(String) && raw.start_with?(RAW_PREFIX) && raw.bytesize <= 128

    active.find_by(token_digest: digest(raw))
  end

  def revoke!(at = Time.current)
    update!(revoked_at: at) unless revoked_at
  end

  def revoked? = revoked_at.present?
end
