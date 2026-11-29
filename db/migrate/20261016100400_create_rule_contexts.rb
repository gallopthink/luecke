class CreateRuleContexts < ActiveRecord::Migration[8.1]
  def change
    create_table :rule_contexts do |t|
      t.string :code, limit: 64, null: false
      t.string :rule_code, limit: 64, null: false
      t.string :grammar_topic, limit: 32, null: false
      t.string :cefr, limit: 2, null: false
      t.integer :points_band, null: false
      t.float :difficulty_weight, null: false, default: 1.0
      t.string :title_de, limit: 120
      t.string :parent_code, limit: 64
      t.json :prerequisites, null: false, default: []
      t.json :attrs, null: false, default: {}
      t.integer :position, null: false, default: 0
      t.string :rulecard_id, limit: 64
      t.boolean :active, null: false, default: true
      t.string :taxonomy_version, limit: 32
      t.timestamps

      t.index :code, unique: true
      t.index :grammar_topic
      t.index %i[cefr position]
      t.index :rule_code

      t.check_constraint "cefr IN ('A1','A2','B1','B2','C1')", name: "rule_contexts_cefr_check"
      t.check_constraint "points_band BETWEEN 1 AND 3", name: "rule_contexts_points_band_check"
    end
  end
end
