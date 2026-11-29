# Two kinds of word memory and word drill: "word"/"ndecl" (the n-Deklination) and "gender" (der, die or das of a noun, apart from any case).
class AddKindToWordStatsAndWordDrills < ActiveRecord::Migration[8.1]
  def change
    add_column :word_stats, :kind, :string, limit: 8, null: false, default: "word"
    remove_index :word_stats, %i[user_id lemma], unique: true
    add_index :word_stats, %i[user_id kind lemma], unique: true
    add_column :word_drills, :kind, :string, limit: 8, null: false, default: "ndecl"
  end
end
