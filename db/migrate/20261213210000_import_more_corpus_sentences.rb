# Enqueues the import of more Tatoeba sentences (Content::CorpusImportJob, in the background; owner, 2026-12-13: more variety).
class ImportMoreCorpusSentences < ActiveRecord::Migration[8.1]
  def up
    Content::CorpusImportJob.perform_later(40_000, 2) if Content::Corpus::Importer::DIR.join("known.tsv").exist?
  rescue StandardError => e
    say "corpus import not queued: #{e.class}: #{e.message}"
  end

  def down; end
end
