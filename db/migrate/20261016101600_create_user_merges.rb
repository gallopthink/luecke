class CreateUserMerges < ActiveRecord::Migration[8.1]
  def change
    create_table :user_merges do |t|
      t.references :source_user, null: false, foreign_key: { to_table: :users }, index: { unique: true }
      t.references :target_user, null: false, foreign_key: { to_table: :users }
      t.json :stats
      t.datetime :merged_at, null: false
      t.timestamps
    end
  end
end
