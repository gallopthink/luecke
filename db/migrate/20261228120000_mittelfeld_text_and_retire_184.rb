# "kommt heute später wegen des Streiks" is fine German too (owner, 2026-12-28): wort.184 leaves, like the other adverbial orders. The
# mittelfeld explanation no longer claims "Danach Zeit, Art, Ort", which is a tendency, not a rule.
class MittelfeldTextAndRetire184 < ActiveRecord::Migration[8.1]
  def up
    return unless table_exists?(:exercises)

    Exercise.where(source: "seed", source_ref: "wort.184").update_all(status: "retired", retired_at: Time.current)
    Exercise.where("trigger_text_de LIKE ?", "%Danach Zeit, Art, Ort.%").find_each do |ex|
      ex.update_columns(trigger_text_de: ex.trigger_text_de.sub(" Danach Zeit, Art, Ort.", ""))
    end
  end

  def down; end
end
