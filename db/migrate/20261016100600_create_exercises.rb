class CreateExercises < ActiveRecord::Migration[8.1]
  def change
    create_table :exercises do |t|
      t.string :public_id, limit: 24, null: false
      t.string :status, limit: 10, null: false, default: "candidate"
      t.string :source, limit: 8, null: false
      t.string :source_ref, limit: 80
      t.string :frame_id, limit: 80, null: false
      t.text :sentence_before, null: false
      t.text :sentence_after, null: false, default: ""
      t.json :chips, null: false
      t.json :gap, null: false
      t.json :answers, null: false
      t.json :token_info, null: false
      t.string :head_lemma, limit: 80
      t.json :lemmas, null: false, default: []
      t.string :domain, limit: 40
      t.string :register, limit: 10
      t.string :cefr, limit: 2, null: false
      t.integer :tier, null: false
      t.boolean :trap, null: false, default: false
      t.string :trigger_key, limit: 80
      t.string :trigger_text_de, limit: 200
      t.references :primary_rule_context, null: false, foreign_key: { to_table: :rule_contexts }, index: false
      t.integer :points_band, null: false
      t.string :normalized_digest, limit: 64, null: false
      t.json :spec
      t.json :validator_results
      t.boolean :unverified, null: false, default: false
      t.references :generation_run, foreign_key: true
      t.integer :served_count, null: false, default: 0
      t.integer :answered_count, null: false, default: 0
      t.integer :correct_count, null: false, default: 0
      t.integer :reports_count, null: false, default: 0
      t.datetime :activated_at
      t.datetime :flagged_at
      t.datetime :retired_at
      t.integer :content_version, null: false, default: 1
      t.timestamps

      t.index :public_id, unique: true
      t.index %i[status primary_rule_context_id cefr tier], name: "index_exercises_pool_query"
      t.index %i[source source_ref], unique: true, where: "source_ref IS NOT NULL", name: "index_exercises_on_source_and_source_ref"
      t.index :normalized_digest, unique: true
      t.index :frame_id
      t.index :head_lemma
      t.index :domain

      t.check_constraint "status IN ('candidate','active','flagged','retired','rejected')", name: "exercises_status_check"
      t.check_constraint "source IN ('seed','mock','claude','manual')", name: "exercises_source_check"
      t.check_constraint "register IS NULL OR register IN ('informal','neutral','formal')", name: "exercises_register_check"
      t.check_constraint "cefr IN ('A1','A2','B1','B2','C1')", name: "exercises_cefr_check"
      t.check_constraint "tier BETWEEN 1 AND 5", name: "exercises_tier_check"
      t.check_constraint "points_band BETWEEN 1 AND 3", name: "exercises_points_band_check"
      t.check_constraint "served_count >= 0 AND answered_count >= 0 AND correct_count >= 0 AND reports_count >= 0", name: "exercises_counters_check"
    end
  end
end
