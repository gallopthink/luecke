# About 14,000 preposition exercises from the Tatoeba corpus (owner, 2026-12-17): imported in the background by Content::PrepCorpusImportJob.
class ImportPrepositionSentencesFromCorpus < ActiveRecord::Migration[8.1]
  def up
    Content::PrepCorpusImportJob.perform_later if Content::Corpus::PrepImporter::FILE.exist?
  rescue StandardError => e
    say "preposition corpus import not queued: #{e.class}: #{e.message}"
  end

  def down; end
end
