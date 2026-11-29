class FriendGroup < ApplicationRecord
  include PublicId
  public_id_prefix "grp"

  MAX_MEMBERS = 50
  MAX_GROUPS_PER_USER = 10
  INVITE_ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ".chars.freeze # Crockford base32: no I, L, O, U
  INVITE_LENGTH = 8
  INVITE_TTL = 30.days

  belongs_to :owner, class_name: "User"
  has_many :group_memberships, dependent: nil
  has_many :members, through: :group_memberships, source: :user

  validates :name, presence: true, length: { maximum: 40 }
  validates :invite_code, presence: true, uniqueness: true, format: { with: /\A[0-9A-HJKMNP-TV-Z]{8}\z/ }

  def self.generate_invite_code
    Array.new(INVITE_LENGTH) { INVITE_ALPHABET[SecureRandom.random_number(INVITE_ALPHABET.size)] }.join
  end

  # `K7M2QX9R` or `k7m2-qx9r` -> `K7M2QX9R`
  def self.normalize_invite_code(raw)
    raw.to_s.upcase.delete("-").strip
  end

  def invite_expired?(at = Time.current) = invite_expires_at.present? && invite_expires_at <= at
end
