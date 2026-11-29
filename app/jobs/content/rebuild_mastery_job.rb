module Content
  # After an admin rejected a sentence: replay the mastery of everybody who answered it, for the rule-contexts it was tagged with.
  class RebuildMasteryJob < ApplicationJob
    queue_as :default

    def perform(exercise_id)
      exercise = ::Exercise.find_by(id: exercise_id) or return
      rc_ids = exercise.exercise_rule_contexts.pluck(:rule_context_id)
      ::User.where(id: ::Attempt.where(exercise_id: exercise.id).select(:user_id)).find_each do |user|
        Learning::MasteryRebuilder.call(user, rc_ids: rc_ids)
      end
    end
  end
end
