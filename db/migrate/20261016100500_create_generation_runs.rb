class CreateGenerationRuns < ActiveRecord::Migration[8.1]
  def change
    create_table :generation_runs do |t|
      t.string :provider, limit: 8, null: false
      t.string :model, limit: 64
      t.references :rule_context, foreign_key: true
      t.string :kind, limit: 10, null: false, default: "topup"
      t.json :spec
      t.string :status, limit: 16, null: false, default: "running"
      t.integer :requested, null: false, default: 0
      t.integer :generated, null: false, default: 0
      t.integer :accepted, null: false, default: 0
      t.integer :rejected, null: false, default: 0
      t.json :rejection_reasons
      t.integer :input_tokens, null: false, default: 0
      t.integer :output_tokens, null: false, default: 0
      t.bigint :cost_micros, null: false, default: 0
      t.date :budget_day, null: false
      t.string :error, limit: 500
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps

      t.index %i[budget_day status]

      t.check_constraint "provider IN ('claude','mock')", name: "generation_runs_provider_check"
      t.check_constraint "kind IN ('topup','manual','seed_fill','generate','verify','polish')", name: "generation_runs_kind_check"
      t.check_constraint "status IN ('running','succeeded','failed','skipped_budget')", name: "generation_runs_status_check"
      t.check_constraint "cost_micros >= 0", name: "generation_runs_cost_check"
    end
  end
end
