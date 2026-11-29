class CreateFriendGroups < ActiveRecord::Migration[8.1]
  def change
    create_table :friend_groups do |t|
      t.string :public_id, limit: 24, null: false
      t.string :name, limit: 40, null: false
      t.string :invite_code, limit: 10, null: false
      t.datetime :invite_expires_at
      t.references :owner, null: false, foreign_key: { to_table: :users }
      t.datetime :archived_at
      t.timestamps

      t.index :public_id, unique: true
      t.index :invite_code, unique: true
    end

    create_table :group_memberships do |t|
      t.references :friend_group, null: false, foreign_key: true, index: false
      t.references :user, null: false, foreign_key: true
      t.string :role, limit: 6, null: false, default: "member"
      t.datetime :joined_at, null: false
      t.timestamps

      t.index %i[friend_group_id user_id], unique: true

      t.check_constraint "role IN ('owner','member')", name: "group_memberships_role_check"
    end
  end
end
