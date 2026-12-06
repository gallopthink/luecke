# Some "Warum dieser Kasus?" texts of the frames are longer than 200 characters ("„sich gewöhnen an“ ist eine feste Verbindung …"). SQLite
# never enforced the limit; Postgres (Render) refuses them and the boot-time grammar:seed failed. The column becomes text everywhere, so a
# new database loaded from db/schema.rb has no limit either.
class TriggerTextWithoutLengthLimitOnPostgres < ActiveRecord::Migration[8.1]
  def up
    change_column :exercises, :trigger_text_de, :text
  end

  def down; end
end
