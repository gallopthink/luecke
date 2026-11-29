# Per-word memory (how reliably a learner gets one specific word right, whatever the rule) and the n-Deklination word drill (a round of
# single-word cards, see Learning::WordDrillPlay).
class CreateWordStatsAndWordDrills < ActiveRecord::Migration[8.1]
  def change
    create_table :word_stats do |t|
      t.integer :user_id, null: false
      t.string :lemma, limit: 80, null: false
      t.integer :attempts, null: false, default: 0
      t.integer :wrong, null: false, default: 0
      t.integer :streak, null: false, default: 0
      t.date :streak_started_on
      t.date :last_correct_on
      t.float :ewma_error, null: false, default: 0.3
      t.boolean :last_result
      t.datetime :last_seen_at
      t.datetime :due_at
      t.timestamps
    end
    add_index :word_stats, %i[user_id lemma], unique: true

    create_table :word_drills do |t|
      t.string :public_id, limit: 24, null: false
      t.integer :user_id, null: false
      t.string :status, limit: 12, null: false, default: "in_progress"
      t.json :cards, null: false
      t.integer :size, null: false
      t.integer :position, null: false, default: 0
      t.integer :correct_count, null: false, default: 0
      t.integer :learned_before, null: false, default: 0
      t.integer :learned_after
      t.string :reason, limit: 12
      t.datetime :started_at
      t.datetime :completed_at
      t.timestamps
    end
    add_index :word_drills, :public_id, unique: true
    add_index :word_drills, %i[user_id status]
  end
end
