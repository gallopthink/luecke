class PointsEvent < ApplicationRecord
  belongs_to :user
  belongs_to :attempt
  has_many :points_event_topics, dependent: nil

  validates :attempt_id, uniqueness: true
  validates :points, :base_points, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :band, inclusion: { in: 1..3 }
  validates :week_key, format: { with: /\A\d{4}-W\d{2}\z/ }
  validates :occurred_at, presence: true
end
