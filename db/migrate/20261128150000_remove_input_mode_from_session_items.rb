# The n-Deklination choice mode lives in word drills now; the per-item input mode was never used.
class RemoveInputModeFromSessionItems < ActiveRecord::Migration[8.1]
  def change
    remove_column :session_items, :input_mode, :string, limit: 8, null: false, default: "type", if_exists: true
  end
end
