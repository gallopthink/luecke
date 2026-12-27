# Mittelfeld sentences whose only task is to order time / manner / place ("fahre am Wochenende mit Freunden ans Meer"): "mit Freunden am
# Wochenende ans Meer" is as good and was marked wrong (owner, 2026-12-27). The pronoun and object orders of the rule stay (those have one
# right order). Also in data/grammar/retired_sentences.yaml, so a reload keeps them out.
class RetireAdverbialOrderSeeds < ActiveRecord::Migration[8.1]
  REFS = %w[wort.167 wort.168 wort.172 wort.174 wort.177 wort.179 wort.181].freeze

  def up
    return unless table_exists?(:exercises)

    n = Exercise.where(source: "seed", source_ref: REFS).where.not(status: "retired").update_all(status: "retired", retired_at: Time.current)
    say "retired #{n} adverbial-order sentences"
  end

  def down; end
end
