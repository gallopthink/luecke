class AttemptRuleContext < ApplicationRecord
  belongs_to :attempt
  belongs_to :rule_context

  validates :rule_context_id, uniqueness: { scope: :attempt_id }
  validates :correct, inclusion: { in: [ true, false ] }
  validates :weight, numericality: { greater_than_or_equal_to: 0 }
end
