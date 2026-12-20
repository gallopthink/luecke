# "Was ___ ein schöner Tag!" was a preposition gap: "was für" is "what kind of", not a preposition, and the case is the phrase's own
# (owner, 2026-12-20). Retired; the import rejects them (Content::Corpus::PrepImporter.was_fuer?).
class RetireWasFuerGaps < ActiveRecord::Migration[8.1]
  def up
    n = 0
    Exercise.where(source: "corpus", status: %w[active candidate flagged]).where("source_ref LIKE ?", "tatoeba:%:pp").find_each do |ex|
      next unless Content::Corpus::PrepImporter.was_fuer?(ex.sentence_before, Array(ex.answers).first.to_s.split.first)

      ex.update_columns(status: "retired", retired_at: Time.current)
      n += 1
    end
    say "was-für gaps retired: #{n}"
  end

  def down; end
end
