class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :public_id, limit: 24, null: false
      t.string :kind, limit: 12, null: false, default: "guest"
      t.string :role, limit: 8, null: false, default: "user"
      t.string :display_name, limit: 20
      t.string :display_name_key, limit: 40
      t.string :level_estimate, limit: 2
      t.float :level_score, null: false, default: 0.0
      t.datetime :placement_completed_at
      t.integer :attempts_count, null: false, default: 0
      t.integer :correct_count, null: false, default: 0
      t.integer :points_total, null: false, default: 0
      t.references :merged_into, foreign_key: { to_table: :users }
      t.datetime :registered_at
      t.datetime :last_seen_at
      t.string :locale, limit: 5, null: false, default: "de"
      t.boolean :name_locked, null: false, default: false
      t.integer :name_reports_count, null: false, default: 0
      t.timestamps

      t.index :public_id, unique: true
      t.index :display_name_key, unique: true, where: "display_name_key IS NOT NULL", name: "index_users_on_display_name_key"
      t.index %i[kind last_seen_at]
      t.index :points_total, where: "display_name IS NOT NULL", name: "index_users_on_points_total_named"

      t.check_constraint "kind IN ('guest','registered')", name: "users_kind_check"
      t.check_constraint "role IN ('user','admin')", name: "users_role_check"
      t.check_constraint "role = 'user' OR kind = 'registered'", name: "users_admin_requires_registered_check"
      t.check_constraint "level_estimate IS NULL OR level_estimate IN ('A1','A2','B1','B2','C1')", name: "users_level_estimate_check"
      t.check_constraint "attempts_count >= 0 AND correct_count >= 0 AND points_total >= 0", name: "users_counters_check"
      t.check_constraint "display_name IS NULL OR (length(display_name) >= 2 AND length(display_name) <= 20)", name: "users_display_name_length_check"
    end
  end
end
