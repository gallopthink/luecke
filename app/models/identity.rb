class Identity < ApplicationRecord
  PASSWORD_MIN_BYTES = 10
  PASSWORD_MAX_BYTES = 72
  EMAIL_FORMAT = /\A[^@\s]+@[^@\s]+\.[^@\s]+\z/

  belongs_to :user

  has_secure_password

  # Stateless password-reset token: 1 hour, and invalid as soon as the password digest changes.
  generates_token_for :password_reset, expires_in: 1.hour do
    password_salt&.last(10)
  end

  validates :provider, inclusion: { in: %w[password] }
  validates :uid, presence: true, length: { maximum: 254 }, uniqueness: { scope: :provider }
  validates :email, presence: true, length: { maximum: 254 }, format: { with: EMAIL_FORMAT }
  validate :password_bytes_within_bounds

  # NFKC, strip, downcase: the identity key and what duplicate checks compare.
  def self.normalize_email(raw)
    raw.to_s.unicode_normalize(:nfkc).strip.downcase
  end

  def self.find_by_email(raw)
    find_by(provider: "password", uid: normalize_email(raw))
  end

  private

  def password_bytes_within_bounds
    return if password.nil? # unchanged digest

    bytes = password.bytesize
    if bytes < PASSWORD_MIN_BYTES
      errors.add(:password, :too_short, count: PASSWORD_MIN_BYTES)
    elsif bytes > PASSWORD_MAX_BYTES
      errors.add(:password, :too_long, count: PASSWORD_MAX_BYTES)
    end
  end
end
