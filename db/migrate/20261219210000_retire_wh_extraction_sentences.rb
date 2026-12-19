# "Wer glaubst du, dass gewinnen wird?" and the like: the question word is taken out of the dass-clause, colloquial at most, not
# standard German (owner, 2026-12-19). Retired from the word-order corpus sentences (Content::Corpus::OrderImporter.wh_extraction?).
class RetireWhExtractionSentences < ActiveRecord::Migration[8.1]
  def up
    n = 0
    Exercise.where(source: "corpus").where("source_ref LIKE ?", "tatoeba:%:wo").where(status: %w[active candidate flagged]).find_each do |ex|
      next unless Content::Corpus::OrderImporter.wh_extraction?(ex.sentence_before, ex.gap["words"])

      ex.update_columns(status: "retired", retired_at: Time.current)
      n += 1
    end
    say "word-order sentences with the question word taken out of the dass-clause retired: #{n}"
  end

  def down; end
end
