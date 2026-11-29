class Attempt < ApplicationRecord
  include PublicId
  public_id_prefix "att"

  belongs_to :user
  belongs_to :exercise
  belongs_to :session_item
  has_many :attempt_rule_contexts, dependent: nil
  has_one :points_event, dependent: nil

  enum :verdict, { correct: "correct", correct_typo: "correct_typo", correct_transliterated: "correct_transliterated", incorrect: "incorrect" },
       prefix: true, validate: true

  validates :client_attempt_id, presence: true, length: { maximum: 36 }, uniqueness: { scope: :user_id }
  validates :answered_at, presence: true
  validates :session_item_id, uniqueness: true
  validates :time_ms, numericality: { in: 0..3_600_000 }, allow_nil: true
  validates :excluded_reason, inclusion: { in: %w[retired] }, allow_nil: true
  validates :correct, inclusion: { in: [ true, false ] }

  scope :counting_for_mastery, -> { where(counts_for_mastery: true) }
end
