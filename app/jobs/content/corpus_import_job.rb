module Content
  # More real sentences from the Tatoeba corpus (data/corpus/known.tsv, prepared locally; absent on servers that never ran
  # Corpus::Importer#prepare: then this does nothing). Owner, 2026-12-13: "import more data from our real corpus to add variety":
  # 240k usable sentences, 13.5k imported so far. Idempotent (source_ref "tatoeba:<id>:<n>"), runs in the background (Solid Queue).
  class CorpusImportJob < ApplicationJob
    queue_as :default

    def perform(limit = 40_000, seed = 2)
      return unless Content::Corpus::Importer::DIR.join("known.tsv").exist?

      started = Time.current
      importer = Content::Corpus::Importer.new
      # sort the corpus again first: the nouns added to the lexicon move sentences from pending.tsv to known.tsv
      if (bz = Content::Corpus::Importer::DIR.join("deu_sentences.tsv.bz2")).exist?
        tsv = Rails.root.join("tmp/deu_sentences.tsv")
        system("bzip2", "-dc", bz.to_s, out: tsv.to_s, exception: false)
        Rails.logger.info("[corpus import] prepared: #{importer.prepare(tsv).to_h}") if tsv.exist? && tsv.size.positive?
        FileUtils.rm_f(tsv)
      end
      result = importer.import!(limit: limit, seed: seed)
      Rails.logger.info("[corpus import] #{result.to_h} in #{(Time.current - started).round}s")
    end
  end
end
