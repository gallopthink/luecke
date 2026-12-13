module Content
  # More real sentences from the Tatoeba corpus (data/corpus/known.tsv, prepared locally; absent on servers that never ran
  # Corpus::Importer#prepare: then this does nothing). Owner, 2026-12-13: "import more data from our real corpus to add variety":
  # 240k usable sentences, 13.5k imported so far. Idempotent (source_ref "tatoeba:<id>:<n>"), runs in the background (Solid Queue).
  class CorpusImportJob < ApplicationJob
    queue_as :default

    def perform(limit = 40_000, seed = 2)
      return unless Content::Corpus::Importer::DIR.join("known.tsv").exist?

      started = Time.current
      result = Content::Corpus::Importer.new.import!(limit: limit, seed: seed)
      Rails.logger.info("[corpus import] #{result.to_h} in #{(Time.current - started).round}s")
    end
  end
end
