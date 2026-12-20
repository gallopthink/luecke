# 28 hand-written sentences for "auf" + surface and islands, which had no or few sentences (owner, 2026-12-20). The plain determiner
# chip after a preposition ("mein", not "meinen") comes with the chip recomputation at boot (Grammar::Inflector#rest_chip).
class LoadAufSurfaceAndIslandSentences < ActiveRecord::Migration[8.1]
  def up
    say "seeds: #{Content::SeedLoader.load!.to_h}"
  end

  def down; end
end
