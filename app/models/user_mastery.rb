# Table `masteries`: a cache of the attempt fold (docs/02-architecture.md 6.2), repairable by MasteryRebuilder.
class UserMastery < ApplicationRecord
  self.table_name = "masteries"

  belongs_to :user
  belongs_to :rule_context

  validates :rule_context_id, uniqueness: { scope: :user_id }
  validates :evidence_succ, :evidence_fail, numericality: { greater_than_or_equal_to: 0 }
  validates :current_tier, inclusion: { in: 1..5 }
  validates :stability_days, numericality: { greater_than: 0 }
end
