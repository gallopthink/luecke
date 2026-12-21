class RuleContext < ApplicationRecord
  CEFR = %w[A1 A2 B1 B2 C1 C2].freeze
  BAND_BY_CEFR = { "A1" => 1, "A2" => 1, "B1" => 2, "B2" => 2, "C1" => 3, "C2" => 3 }.freeze

  has_many :exercise_rule_contexts, dependent: nil
  has_many :exercises, through: :exercise_rule_contexts
  has_many :user_masteries, class_name: "UserMastery", dependent: nil
  has_many :attempt_rule_contexts, dependent: nil

  validates :code, :rule_code, :grammar_topic, presence: true
  validates :code, uniqueness: true, length: { maximum: 64 }
  validates :cefr, inclusion: { in: CEFR }
  validates :points_band, inclusion: { in: 1..3 }
  validates :difficulty_weight, numericality: { greater_than: 0 }

  scope :active, -> { where(active: true) }

  def self.points_band_for(cefr) = BAND_BY_CEFR.fetch(cefr)
end
