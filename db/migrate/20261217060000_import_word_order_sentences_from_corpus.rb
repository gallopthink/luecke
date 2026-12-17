# About 24,000 word-order exercises from the Tatoeba corpus (owner, 2026-12-17: "240 is too little, pull more from the corpus"):
# imported in the background by Content::OrderCorpusImportJob.
class ImportWordOrderSentencesFromCorpus < ActiveRecord::Migration[8.1]
  def up
    Content::OrderCorpusImportJob.perform_later if Content::Corpus::OrderImporter::FILE.exist?
  rescue StandardError => e
    say "word-order corpus import not queued: #{e.class}: #{e.message}"
  end

  def down; end
end
