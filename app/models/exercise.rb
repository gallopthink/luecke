class Exercise < ApplicationRecord
  include PublicId
  public_id_prefix "ex"

  belongs_to :primary_rule_context, class_name: "RuleContext"
  belongs_to :generation_run, optional: true
  has_many :exercise_rule_contexts, dependent: nil
  has_many :rule_contexts, through: :exercise_rule_contexts
  has_many :session_items, dependent: nil
  has_many :attempts, dependent: nil
  has_many :error_reports, dependent: nil

  enum :status, { candidate: "candidate", active: "active", flagged: "flagged", retired: "retired", rejected: "rejected" },
       default: "candidate", prefix: true, validate: true
  enum :source, { seed: "seed", mock: "mock", claude: "claude", manual: "manual", corpus: "corpus" }, prefix: true, validate: true

  validates :frame_id, :cefr, :normalized_digest, presence: true
  validates :sentence_before, presence: true
  validates :sentence_after, exclusion: { in: [ nil ] }
  validates :cefr, inclusion: { in: RuleContext::CEFR }
  validates :tier, inclusion: { in: 1..5 }
  validates :points_band, inclusion: { in: 1..3 }
  validates :register, inclusion: { in: %w[informal neutral formal] }, allow_nil: true
  validates :normalized_digest, uniqueness: true
  validates :source_ref, uniqueness: { scope: :source }, allow_nil: true
  validates :chips, :gap, :answers, :token_info, presence: true

  scope :servable, -> { where(status: "active") }
end
