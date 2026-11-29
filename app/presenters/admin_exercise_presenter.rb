# JSON shape of components/schemas/AdminExercise (answers and rule-context codes: admin only).
class AdminExercisePresenter
  def self.call(exercise)
    tagged = exercise.exercise_rule_contexts.includes(:rule_context).sort_by { |e| e.role == "primary" ? 0 : 1 }.map { |e| e.rule_context.code }
    {
      id: exercise.public_id, status: exercise.status, source: exercise.source, sentence_before: exercise.sentence_before,
      sentence_after: exercise.sentence_after.to_s, chips: Array(exercise.chips), answers: Array(exercise.answers), rc_codes: tagged,
      primary_rc_code: exercise.primary_rule_context.code, cefr: exercise.cefr, tier: exercise.tier, domain: exercise.domain,
      register: exercise.register, frame_id: exercise.frame_id, unverified: exercise.unverified ? true : false,
      validator_results: exercise.validator_results || {}, spec: exercise.spec || {},
      stats: { served: exercise.served_count, answered: exercise.answered_count, correct: exercise.correct_count, reports: exercise.reports_count }
    }
  end
end
