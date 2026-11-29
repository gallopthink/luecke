class PointsEventTopic < ApplicationRecord
  belongs_to :points_event
  belongs_to :user

  validates :grammar_topic, presence: true
  validates :grammar_topic, uniqueness: { scope: :points_event_id }
  validates :week_key, format: { with: /\A\d{4}-W\d{2}\z/ }
  validates :points, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :occurred_at, presence: true
end
