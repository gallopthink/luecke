# The owner's debug view (Learning::DebugLog) shows for admins only; the owner is the first registered account of this installation
# (owner, 2026-12-13: "a debug mode only for me as a user"). Nothing changes where an admin already exists.
class OwnerIsAdmin < ActiveRecord::Migration[8.1]
  def up
    return if User.where(role: "admin").exists?

    owner = User.where(kind: "registered").order(:id).first or return
    owner.update_columns(role: "admin")
  end

  def down; end
end
