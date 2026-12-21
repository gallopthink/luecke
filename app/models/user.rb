class User < ApplicationRecord
  include PublicId
  public_id_prefix "usr"

  LEVELS = %w[A1 A2 B1 B2 C1 C2].freeze
  PLACEMENT_TARGET = 20
  LAST_SEEN_RESOLUTION = 10.minutes

  has_one :identity, -> { where(provider: "password") }, dependent: nil, inverse_of: :user
  has_many :identities, dependent: nil
  has_many :auth_tokens, dependent: nil
  has_many :learning_sessions, dependent: nil
  has_many :session_items, dependent: nil
  has_many :attempts, dependent: nil
  has_many :user_masteries, class_name: "UserMastery", dependent: nil
  has_many :points_events, dependent: nil
  has_many :progress_snapshots, dependent: nil
  has_many :word_stats, dependent: nil
  has_many :word_drills, dependent: nil
  has_many :group_memberships, dependent: nil
  has_many :friend_groups, through: :group_memberships
  has_many :owned_groups, class_name: "FriendGroup", foreign_key: :owner_id, dependent: nil, inverse_of: :owner
  has_many :error_reports, dependent: nil
  belongs_to :merged_into, class_name: "User", optional: true

  enum :kind, { guest: "guest", registered: "registered" }, default: "guest", validate: true
  enum :role, { user: "user", admin: "admin" }, default: "user", prefix: true, validate: true

  validates :display_name, length: { in: 2..20 }, allow_nil: true
  validates :display_name_key, uniqueness: true, allow_nil: true
  validates :level_estimate, inclusion: { in: LEVELS }, allow_nil: true
  validates :attempts_count, :correct_count, :points_total, numericality: { greater_than_or_equal_to: 0 }
  validate :admin_must_be_registered

  scope :stale_guests_without_progress, ->(before) { guest.where(attempts_count: 0, merged_into_id: nil).where("last_seen_at < ?", before) }

  def admin? = role_admin?

  def placement_done? = attempts_count >= PLACEMENT_TARGET

  # Hidden until placement is reliable (AC-12).
  def public_level_estimate = placement_done? ? level_estimate : nil

  # A reliable level above the last celebrated one (users without a record are marked silently, so the first estimate is not a "level up").
  def level_up_pending?
    return false unless (current = public_level_estimate)

    celebrated = celebrated_level
    return false if celebrated.nil?

    LEVELS.index(current) > LEVELS.index(celebrated)
  end

  def leaderboard_eligible? = display_name.present?

  def email = identity&.email

  def has_progress? = attempts_count.positive?

  def touch_last_seen!(at = Time.current)
    return if last_seen_at && last_seen_at > at - LAST_SEEN_RESOLUTION

    update_columns(last_seen_at: at)
  end

  private

  def admin_must_be_registered
    errors.add(:role, :admin_requires_registered) if role_admin? && !registered?
  end
end
