class ProgressSnapshot < ApplicationRecord
  belongs_to :user

  scope :recent_first, -> { order(day: :desc) }
end
