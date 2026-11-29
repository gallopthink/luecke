class CreateLearningSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :learning_sessions do |t|
      t.string :public_id, limit: 24, null: false
      t.references :user, null: false, foreign_key: true, index: false
      t.string :status, limit: 11, null: false, default: "in_progress"
      t.integer :size, null: false, default: 10
      t.boolean :placement, null: false, default: false
      t.json :plan
      t.integer :answered_count, null: false, default: 0
      t.integer :correct_count, null: false, default: 0
      t.integer :points_earned, null: false, default: 0
      t.json :recap
      t.datetime :started_at
      t.datetime :last_activity_at
      t.datetime :completed_at
      t.datetime :abandoned_at
      t.timestamps

      t.index :public_id, unique: true
      t.index :user_id, unique: true, where: "status = 'in_progress'", name: "index_learning_sessions_one_open_per_user"
      t.index %i[user_id started_at]
      t.index %i[status last_activity_at]

      t.check_constraint "status IN ('in_progress','completed','abandoned')", name: "learning_sessions_status_check"
      t.check_constraint "size > 0", name: "learning_sessions_size_check"
    end
  end
end
