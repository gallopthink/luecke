class CreateErrorReports < ActiveRecord::Migration[8.1]
  def change
    create_table :error_reports do |t|
      t.string :public_id, limit: 24, null: false
      t.string :kind, limit: 8, null: false, default: "sentence"
      t.references :exercise, foreign_key: true, index: false
      t.references :reported_user, foreign_key: { to_table: :users }, index: false
      t.references :user, null: false, foreign_key: true, index: false
      t.references :session_item, foreign_key: true
      t.string :category, limit: 14, null: false
      t.text :note
      t.string :status, limit: 8, null: false, default: "open"
      t.string :resolution, limit: 18
      t.boolean :counted, null: false, default: true
      t.string :reporter_kind, limit: 10, null: false
      t.integer :times_reported, null: false, default: 1
      t.references :reviewed_by, foreign_key: { to_table: :users }
      t.datetime :reviewed_at
      t.text :review_note
      t.timestamps

      t.index :public_id, unique: true
      t.index %i[kind exercise_id user_id], unique: true, name: "index_error_reports_unique_sentence_report"
      t.index %i[kind reported_user_id user_id], unique: true, name: "index_error_reports_unique_name_report"
      t.index %i[status created_at]
      t.index :exercise_id
      t.index :reported_user_id
      t.index %i[user_id created_at]

      t.check_constraint "kind IN ('sentence','name')", name: "error_reports_kind_check"
      t.check_constraint "category IN ('wrong_answer','unnatural','ambiguous','other','inappropriate','impersonation')", name: "error_reports_category_check"
      t.check_constraint "status IN ('open','resolved')", name: "error_reports_status_check"
      t.check_constraint "resolution IS NULL OR resolution IN ('sentence_approved','sentence_rejected','name_ok','name_renamed','name_locked')", name: "error_reports_resolution_check"
      t.check_constraint "reporter_kind IN ('guest','registered')", name: "error_reports_reporter_kind_check"
      t.check_constraint "(kind = 'sentence' AND exercise_id IS NOT NULL) OR (kind = 'name' AND reported_user_id IS NOT NULL)", name: "error_reports_target_check"
      t.check_constraint "times_reported >= 1", name: "error_reports_times_reported_check"
    end
  end
end
