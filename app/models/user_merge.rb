class UserMerge < ApplicationRecord
  belongs_to :source_user, class_name: "User"
  belongs_to :target_user, class_name: "User"

  validates :source_user_id, uniqueness: true
  validates :merged_at, presence: true
end
