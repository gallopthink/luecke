class AddCelebratedLevelToUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :celebrated_level, :string, limit: 2
    # Everybody who already has a reliable level starts at A1, so a level reached before this feature is still celebrated once.
    execute "UPDATE users SET celebrated_level = 'A1' WHERE attempts_count >= 1 AND level_estimate IS NOT NULL"
  end

  def down = remove_column :users, :celebrated_level
end
