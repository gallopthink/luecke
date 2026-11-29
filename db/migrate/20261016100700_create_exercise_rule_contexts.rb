class CreateExerciseRuleContexts < ActiveRecord::Migration[8.1]
  def change
    create_table :exercise_rule_contexts do |t|
      t.references :exercise, null: false, foreign_key: true, index: false
      t.references :rule_context, null: false, foreign_key: true, index: false
      t.string :role, limit: 9, null: false
      t.json :slots, null: false, default: []
      t.timestamps

      t.index %i[exercise_id rule_context_id], unique: true, name: "index_exercise_rule_contexts_unique_pair"
      t.index :exercise_id, unique: true, where: "role = 'primary'", name: "index_exercise_rule_contexts_one_primary"
      t.index %i[rule_context_id exercise_id]

      t.check_constraint "role IN ('primary','secondary')", name: "exercise_rule_contexts_role_check"
    end
  end
end
