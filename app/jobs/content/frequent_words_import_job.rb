module Content
  # Sentences for the most frequent German words the pool lacks (owner, 2026-12-19: "look at the list of the 5000 most used words in
  # German, and make sure they are mostly present in the corpus"). data/grammar/frequent_targets.txt lists the lemmas of the 5,000
  # most frequent (Leipzig corpora list) with fewer than 5 sentences; their nouns were added to the lexicon (script/grammar/src/
  # nouns_f.txt). This sorts the Tatoeba corpus again with the new nouns and imports up to PER_WORD sentences per word, rarest first.
  class FrequentWordsImportJob < ApplicationJob
    queue_as :default
    PER_WORD = 12
    TARGETS = Rails.root.join("data/grammar/frequent_targets.txt")

    def perform(limit = 12_000)
      return unless Content::Corpus::Importer::DIR.join("deu_sentences.tsv.bz2").exist? || Content::Corpus::Importer::DIR.join("known.tsv").exist?

      started = Time.current
      importer = Content::Corpus::Importer.new
      if (bz = Content::Corpus::Importer::DIR.join("deu_sentences.tsv.bz2")).exist?
        tsv = Rails.root.join("tmp/deu_sentences.tsv")
        system("bzip2", "-dc", bz.to_s, out: tsv.to_s, exception: false)
        Rails.logger.info("[frequent words] prepared: #{importer.prepare(tsv).to_h}") if tsv.exist? && tsv.size.positive?
        FileUtils.rm_f(tsv)
      end
      words = TARGETS.readlines(chomp: true).reject { |l| l.start_with?("#") || l.strip.empty? }.to_set
      result = importer.import!(limit: limit, seed: 3, prefer: words, per_word: PER_WORD)
      Rails.logger.info("[frequent words] #{result.to_h} in #{(Time.current - started).round}s")
    end
  end
end
