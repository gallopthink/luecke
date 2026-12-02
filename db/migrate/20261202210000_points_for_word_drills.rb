# Points for the multiple-choice drill: a points event comes either from a sentence attempt or from one card of a word drill.
class PointsForWordDrills < ActiveRecord::Migration[8.1]
  def change
    change_column_null :points_events, :attempt_id, true
    add_reference :points_events, :word_drill, foreign_key: true, null: true
    add_column :points_events, :card_index, :integer
    add_index :points_events, [ :word_drill_id, :card_index ], unique: true, where: "word_drill_id IS NOT NULL"
  end
end
