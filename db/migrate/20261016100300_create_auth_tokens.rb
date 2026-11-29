class CreateAuthTokens < ActiveRecord::Migration[8.1]
  def change
    create_table :auth_tokens do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.string :token_digest, limit: 64, null: false
      t.string :purpose, limit: 8, null: false
      t.string :client, limit: 16
      t.string :user_agent, limit: 255
      t.datetime :last_used_at
      t.datetime :expires_at, null: false
      t.datetime :revoked_at
      t.timestamps

      t.index :token_digest, unique: true
      t.index %i[user_id revoked_at]
      t.index :expires_at

      t.check_constraint "purpose IN ('guest','session')", name: "auth_tokens_purpose_check"
    end
  end
end
