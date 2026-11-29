class SessionItem < ApplicationRecord
  include PublicId
  public_id_prefix "itm"

  belongs_to :learning_session
  belongs_to :user
  belongs_to :exercise
  belongs_to :rule_context
  has_one :attempt, dependent: nil
  has_many :error_reports, dependent: nil

  enum :slot_kind, { drill: "drill", frontier: "frontier", review: "review", placement: "placement" }, prefix: true, validate: true
  enum :status, { served: "served", answered: "answered", replaced: "replaced" }, default: "served", prefix: true, validate: true

  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :chip_order, presence: true
end
