# Word order B1 to C1 (owner, 2026-12-20: "we need more, this needs to go up to C2" -> "(B) yes"): six new rule-contexts (Nebensatz im
# Vorfeld, verschachtelte Nebensätze, Te-Ka-Mo-Lo, je … desto, Bedingung ohne wenn, Partizip vor dem Nomen), their seeds, and about 1,900
# corpus sentences (data/order_corpus_hard.tsv) imported in the background.
class HarderWordOrder < ActiveRecord::Migration[8.1]
  def up
    return unless table_exists?(:exercises)

    Grammar::Registry.reload!
    Content::RuleContextSync.call
    say "seeds: #{Content::SeedLoader.load!.to_h}"
    Content::OrderCorpusImportJob.perform_later(nil, "data/order_corpus_hard.tsv")
  end

  def down; end
end
