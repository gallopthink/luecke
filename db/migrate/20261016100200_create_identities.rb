class CreateIdentities < ActiveRecord::Migration[8.1]
  def change
    create_table :identities do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.string :provider, limit: 16, null: false
      t.string :uid, limit: 254, null: false
      t.string :email, limit: 254
      t.string :password_digest, limit: 255
      t.datetime :verified_at
      t.datetime :last_login_at
      t.timestamps

      t.index %i[provider uid], unique: true
      t.index %i[user_id provider], unique: true
    end
  end
end
