# Sentences for the most frequent German words the pool lacked (owner, 2026-12-19): 378 nouns added to the lexicon
# (script/grammar/src/nouns_f.txt), then Tatoeba sentences with the words of data/grammar/frequent_targets.txt first, in the background.
class ImportFrequentWordSentences < ActiveRecord::Migration[8.1]
  def up
    Content::FrequentWordsImportJob.perform_later
    say "frequent-word corpus import queued"
  end

  def down; end
end
