# Prepositions with a fixed case (PREP.FEST.AKK / DAT / GEN: durch, ohne, gegenüber, außer, wegen, trotz, während …) and the rarer two-way
# prepositions (hinter, neben, zwischen, unter, über, vor) from data/prep_corpus_fest.tsv (owner, 2026-12-20: "why am I not seeing more
# exotic prepositions" -> "(A) yes"). The seed chips are reloaded too (Monaten -> Monate: the chips no longer show the case).
class FixedCasePrepositions < ActiveRecord::Migration[8.1]
  def up
    return unless table_exists?(:exercises)

    Grammar::Registry.reload!
    Content::RuleContextSync.call
    say "seeds: #{Content::SeedLoader.load!.to_h}"
    result = Content::Corpus::PrepImporter.new(file: Content::Corpus::PrepImporter::FEST_FILE).import!
    say "fixed-case prepositions: #{result.to_h}"
  end

  def down; end
end
