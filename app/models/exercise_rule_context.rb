class ExerciseRuleContext < ApplicationRecord
  belongs_to :exercise
  belongs_to :rule_context

  enum :role, { primary: "primary", secondary: "secondary" }, prefix: true, validate: true

  validates :rule_context_id, uniqueness: { scope: :exercise_id }
  validate :single_primary_per_exercise

  private

  def single_primary_per_exercise
    return unless role_primary? && exercise_id

    clash = self.class.where(exercise_id: exercise_id, role: "primary").where.not(id: id).exists?
    errors.add(:role, :taken) if clash
  end
end
