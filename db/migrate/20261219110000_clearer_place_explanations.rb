# Place explanations for the same question as the sentence, with the case and the contraction spelled out (owner, 2026-12-19:
# "ins Ausland … „in“: drin … im Kino — explanation is still confusing"; Content::PrepWhy). Corpus sentences and the hand-written ones.
class ClearerPlaceExplanations < ActiveRecord::Migration[8.1]
  def up
    n = 0
    Exercise.where(source: "corpus").where("source_ref LIKE ?", "tatoeba:%:pp").where(status: %w[active candidate flagged]).find_each do |ex|
      kind = ex.gap["kind"].to_s
      next unless kind.start_with?("ort_")

      text = Content::PrepWhy.place(kind, Array(ex.answers).first)
      next if text == ex.trigger_text_de

      ex.update_columns(trigger_text_de: text)
      n += 1
    end
    say "corpus place explanations rewritten: #{n}"
    say "seeds: #{Content::SeedLoader.load!.to_h}"
  end

  def down; end
end
