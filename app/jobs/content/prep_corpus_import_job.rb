module Content
  # Preposition exercises from real Tatoeba sentences (data/prep_corpus.tsv, Content::Corpus::PrepImporter), in the background:
  # about 14,000 sentences, 15 to 25 minutes. Idempotent.
  class PrepCorpusImportJob < ApplicationJob
    queue_as :default

    def perform(limit = nil, file = nil)
      started = Time.current
      importer = file ? Content::Corpus::PrepImporter.new(file: Rails.root.join(file)) : Content::Corpus::PrepImporter.new
      result = importer.import!(limit: limit)
      Rails.logger.info("[prep corpus import] #{result.to_h} in #{(Time.current - started).round}s")
    end
  end
end
