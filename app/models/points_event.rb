class PointsEvent < ApplicationRecord
  belongs_to :user
  belongs_to :attempt, optional: true
  belongs_to :word_drill, optional: true # a right card of the multiple-choice drill
  has_many :points_event_topics, dependent: nil

  validates :attempt_id, uniqueness: true, allow_nil: true
  validate { errors.add(:base, "needs an attempt or a word drill card") unless attempt_id || (word_drill_id && card_index) }
  validates :points, :base_points, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :band, inclusion: { in: 1..3 }
  validates :week_key, format: { with: /\A\d{4}-W\d{2}\z/ }
  validates :occurred_at, presence: true
end
