# Real-world sentences (Tatoeba, CC BY 2.0 FR) enter the pool as source "corpus".
class AllowCorpusSource < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :exercises, name: "exercises_source_check"
    add_check_constraint :exercises, "source IN ('seed','mock','claude','manual','corpus')", name: "exercises_source_check"
  end

  def down
    execute "DELETE FROM exercises WHERE source = 'corpus'"
    remove_check_constraint :exercises, name: "exercises_source_check"
    add_check_constraint :exercises, "source IN ('seed','mock','claude','manual')", name: "exercises_source_check"
  end
end
