class GroupMembership < ApplicationRecord
  belongs_to :friend_group
  belongs_to :user

  enum :role, { owner: "owner", member: "member" }, default: "member", prefix: true, validate: true

  validates :user_id, uniqueness: { scope: :friend_group_id }
  validates :joined_at, presence: true
  validate :within_limits, on: :create

  private

  def within_limits
    errors.add(:base, :group_full) if friend_group && self.class.where(friend_group_id: friend_group_id).count >= FriendGroup::MAX_MEMBERS
    errors.add(:base, :too_many_groups) if user && self.class.where(user_id: user_id).count >= FriendGroup::MAX_GROUPS_PER_USER
  end
end
