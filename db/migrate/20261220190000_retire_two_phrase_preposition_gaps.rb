# Preposition gaps that run over two phrases ("um drei die Toilette", "auf der dem Hotel"), owner 2026-12-20.
class RetireTwoPhrasePrepositionGaps < ActiveRecord::Migration[8.1]
  def up
    n = 0
    Exercise.where(source: "corpus", status: %w[active candidate flagged]).where("source_ref LIKE ?", "tatoeba:%:pp").find_each do |ex|
      next unless Content::Corpus::PrepImporter.two_phrases?(Array(ex.answers).first.to_s.split.drop(1))

      ex.update_columns(status: "retired", retired_at: Time.current)
      n += 1
    end
    say "two-phrase preposition gaps retired: #{n}"
  end

  def down; end
end
