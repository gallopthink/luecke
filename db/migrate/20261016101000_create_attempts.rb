class CreateAttempts < ActiveRecord::Migration[8.1]
  def change
    create_table :attempts do |t|
      t.string :public_id, limit: 24, null: false
      t.references :user, null: false, foreign_key: true, index: false
      t.references :exercise, null: false, foreign_key: true
      t.references :session_item, null: false, foreign_key: true, index: { unique: true }
      t.string :client_attempt_id, limit: 36, null: false
      t.string :raw_answer, limit: 200
      t.string :normalized_answer, limit: 200
      t.string :verdict, limit: 22, null: false
      t.boolean :correct, null: false
      t.string :matched_variant, limit: 200
      t.json :diagnosis
      t.json :feedback
      t.integer :time_ms
      t.boolean :counts_for_mastery, null: false, default: true
      t.string :excluded_reason, limit: 20
      t.datetime :answered_at, null: false
      t.timestamps

      t.index :public_id, unique: true
      t.index %i[user_id client_attempt_id], unique: true
      t.index %i[user_id answered_at]

      t.check_constraint "verdict IN ('correct','correct_typo','correct_transliterated','incorrect')", name: "attempts_verdict_check"
      t.check_constraint "time_ms IS NULL OR (time_ms >= 0 AND time_ms <= 3600000)", name: "attempts_time_ms_check"
      t.check_constraint "excluded_reason IS NULL OR excluded_reason = 'retired'", name: "attempts_excluded_reason_check"
    end
  end
end
