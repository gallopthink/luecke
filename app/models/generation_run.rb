class GenerationRun < ApplicationRecord
  belongs_to :rule_context, optional: true
  has_many :exercises, dependent: nil

  enum :provider, { claude: "claude", mock: "mock" }, prefix: true, validate: true
  enum :kind, { topup: "topup", manual: "manual", seed_fill: "seed_fill", generate: "generate", verify: "verify" },
       default: "topup", prefix: true, validate: true
  enum :status, { running: "running", succeeded: "succeeded", failed: "failed", skipped_budget: "skipped_budget" },
       default: "running", prefix: true, validate: true

  validates :budget_day, presence: true
  validates :cost_micros, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
