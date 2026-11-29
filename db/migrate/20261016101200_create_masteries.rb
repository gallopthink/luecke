class CreateMasteries < ActiveRecord::Migration[8.1]
  def change
    create_table :masteries do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :rule_context, null: false, foreign_key: true, index: false
      t.float :evidence_succ, null: false, default: 0.0
      t.float :evidence_fail, null: false, default: 0.0
      t.integer :n_attempts, null: false, default: 0
      t.integer :n_correct, null: false, default: 0
      t.string :recent_results, limit: 8, null: false, default: ""
      t.integer :consecutive_correct, null: false, default: 0
      t.float :stability_days, null: false, default: 1.0
      t.datetime :last_seen_at
      t.datetime :due_at
      t.integer :current_tier, null: false, default: 1
      t.timestamps

      t.index %i[user_id rule_context_id], unique: true
      t.index %i[user_id due_at]
      t.index %i[user_id last_seen_at]
      t.index :rule_context_id

      t.check_constraint "current_tier BETWEEN 1 AND 5", name: "masteries_current_tier_check"
      t.check_constraint "evidence_succ >= 0 AND evidence_fail >= 0", name: "masteries_evidence_check"
    end
  end
end
