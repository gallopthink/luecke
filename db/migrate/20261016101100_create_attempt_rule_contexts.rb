class CreateAttemptRuleContexts < ActiveRecord::Migration[8.1]
  def change
    create_table :attempt_rule_contexts do |t|
      t.references :attempt, null: false, foreign_key: true, index: false
      t.references :rule_context, null: false, foreign_key: true
      t.boolean :correct, null: false
      t.float :weight, null: false, default: 1.0
      t.timestamps

      t.index %i[attempt_id rule_context_id], unique: true, name: "index_attempt_rule_contexts_unique_pair"

      t.check_constraint "weight >= 0", name: "attempt_rule_contexts_weight_check"
    end
  end
end
