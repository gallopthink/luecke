module Content
  # Word-order exercises from real Tatoeba sentences (data/order_corpus.tsv, Content::Corpus::OrderImporter), in the background:
  # about 24,000 sentences, 15 to 30 minutes. Idempotent; a second run only adds what is missing.
  class OrderCorpusImportJob < ApplicationJob
    queue_as :default

    def perform(limit = nil, file = nil)
      started = Time.current
      importer = file ? Content::Corpus::OrderImporter.new(file: Rails.root.join(file)) : Content::Corpus::OrderImporter.new
      result = importer.import!(limit: limit)
      Rails.logger.info("[order corpus import] #{result.to_h} in #{(Time.current - started).round}s")
    end
  end
end
