# The 28 "auf" sentences of 20261220090000 were inserted in the middle of the preposition seeds, which moved the later seed ids: the
# load gave existing exercises other sentences. The new sentences are now appended at the end; loading the seeds again puts every
# exercise back to its own sentence (the passive texts of verb_seeds.yaml come with it).
class RestorePrepositionSeedIds < ActiveRecord::Migration[8.1]
  def up
    say "seeds: #{Content::SeedLoader.load!.to_h}"
  end

  def down; end
end
