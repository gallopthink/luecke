class CreateSessionItems < ActiveRecord::Migration[8.1]
  def change
    create_table :session_items do |t|
      t.string :public_id, limit: 24, null: false
      t.references :learning_session, null: false, foreign_key: true, index: false
      t.references :user, null: false, foreign_key: true, index: false
      t.references :exercise, null: false, foreign_key: true
      t.references :rule_context, null: false, foreign_key: true
      t.integer :position, null: false
      t.string :slot_kind, limit: 10, null: false
      t.integer :target_tier
      t.json :chip_order, null: false
      t.string :status, limit: 8, null: false, default: "served"
      t.datetime :served_at
      t.datetime :answered_at
      t.string :replaced_reason, limit: 20
      t.timestamps

      t.index :public_id, unique: true
      t.index %i[learning_session_id position], unique: true, where: "status <> 'replaced'", name: "index_session_items_position_unique_unless_replaced"
      t.index %i[user_id served_at]
      t.index %i[user_id exercise_id]

      t.check_constraint "slot_kind IN ('drill','frontier','review','placement')", name: "session_items_slot_kind_check"
      t.check_constraint "status IN ('served','answered','replaced')", name: "session_items_status_check"
      t.check_constraint "position >= 1", name: "session_items_position_check"
    end
  end
end
