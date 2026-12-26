# The three migrations of 2026-12-20 (C2, fixed-case prepositions, harder word order) ran while the code was only half copied to the Mac,
# so their background imports failed (taxonomy check: "comparison of Integer with nil"). Same steps again, with all of the code in place;
# every step skips what already exists.
class RedoNewRulesImport < ActiveRecord::Migration[8.1]
  def up
    return unless table_exists?(:exercises)

    Grammar::Registry.reload!
    Content::RuleContextSync.call
    say "seeds: #{Content::SeedLoader.load!.to_h}"
    Content::PrepCorpusImportJob.perform_later(nil, "data/prep_corpus_fest.tsv")
    Content::OrderCorpusImportJob.perform_later(nil, "data/order_corpus_hard.tsv")
  end

  def down; end
end
