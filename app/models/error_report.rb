class ErrorReport < ApplicationRecord
  include PublicId
  public_id_prefix "rep"

  SENTENCE_CATEGORIES = %w[wrong_answer unnatural ambiguous other].freeze
  NAME_CATEGORIES = %w[inappropriate impersonation other].freeze

  belongs_to :exercise, optional: true
  belongs_to :reported_user, class_name: "User", optional: true
  belongs_to :user
  belongs_to :session_item, optional: true
  belongs_to :reviewed_by, class_name: "User", optional: true

  enum :kind, { sentence: "sentence", name: "name" }, default: "sentence", prefix: :for, validate: true
  enum :status, { open: "open", resolved: "resolved" }, default: "open", prefix: true, validate: true
  enum :reporter_kind, { guest: "guest", registered: "registered" }, prefix: :reporter, validate: true

  validates :note, length: { maximum: 500 }
  validates :times_reported, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :resolution, inclusion: { in: %w[sentence_approved sentence_rejected name_ok name_renamed name_locked] }, allow_nil: true
  validate :target_matches_kind
  validate :category_matches_kind

  private

  def target_matches_kind
    errors.add(:exercise, :blank) if for_sentence? && exercise_id.nil?
    errors.add(:reported_user, :blank) if for_name? && reported_user_id.nil?
  end

  def category_matches_kind
    allowed = for_name? ? NAME_CATEGORIES : SENTENCE_CATEGORIES
    errors.add(:category, :inclusion) unless allowed.include?(category)
  end
end
