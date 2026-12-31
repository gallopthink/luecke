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

  # The explanation of a place preposition is built when it is read, from the question type and the answer (Content::PrepWhy), so a
  # better wording reaches every sentence at once, without rewriting thousands of rows (owner, 2026-12-19: "can't you interpolate at
  # run time?"). Every other explanation is the stored text.
  def trigger_text_de
    g = gap
    # "Was für einen Garten hast du!": "für" is no preposition here, the case is the phrase's role (owner, 2026-12-20: "a very useful edge
    # case … just not sorted under preposition"); the import had written "Nach „für“ steht der Akkusativ."
    if g.is_a?(Hash) && g["type"] == "np" && sentence_before.to_s.strip.match?(/(\A|\s)[Ww]as für\z/)
      return Content::WasFuer.why(g["case"], Array(answers).first, sentence_after) || super
    end
    return super unless g.is_a?(Hash) && g["type"] == "prep" && Array(answers).first.present?
    return Content::PrepWhy.place(g["kind"], Array(answers).first) if g["kind"].to_s.start_with?("ort_")
    # a fixed preposition: the verb or adjective that asks for it, named (Content::PrepVerbs), else the stored text
    if g["kind"].to_s.start_with?("verb_")
      return Content::PrepVerbs.why(g["kind"], Array(answers).first, "#{sentence_before} #{sentence_after}") || super
    end

    super
  end

  validates :frame_id, :cefr, :normalized_digest, presence: true
  validates :sentence_before, presence: true, unless: -> { gap.is_a?(Hash) && gap["type"] == "order" && Content::Corpus::OrderImporter::OPENING.include?(gap["kind"].to_s) }
  validates :sentence_before, exclusion: { in: [ nil ] }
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
