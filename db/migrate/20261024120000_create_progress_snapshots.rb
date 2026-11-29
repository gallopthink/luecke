# One row per user and day: the learner's level score and the effective mastery of every practised rule-context, so the Stärken page can
# show what improved or slipped since last week. The mastery table itself only holds the current state.
class CreateProgressSnapshots < ActiveRecord::Migration[8.1]
  def change
    create_table :progress_snapshots do |t|
      t.references :user, null: false, foreign_key: true
      t.date :day, null: false
      t.string :level, limit: 2
      t.float :level_score, null: false, default: 0.0
      t.integer :attempts, null: false, default: 0
      t.json :mastery, null: false, default: {}
      t.timestamps
    end
    add_index :progress_snapshots, %i[user_id day], unique: true
  end
end
