# Table `learning_sessions`; the service module for session logic is Learning::Session.
class LearningSession < ApplicationRecord
  include PublicId
  public_id_prefix "ses"

  belongs_to :user
  has_many :session_items, dependent: nil

  enum :status, { in_progress: "in_progress", completed: "completed", abandoned: "abandoned" },
       default: "in_progress", validate: true

  validates :size, numericality: { greater_than: 0 }
  validates :user_id, uniqueness: { conditions: -> { where(status: "in_progress") } }, if: :in_progress?
end
