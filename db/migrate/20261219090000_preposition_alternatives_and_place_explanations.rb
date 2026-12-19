# Prepositions (owner, 2026-12-19):
# - equally right prepositions are accepted ("bei der Arbeit" for "auf der Arbeit", "an Weihnachten" for "zu Weihnachten"; Content::PrepEquivalents)
# - corpus place sentences where the sentence does not decide the preposition ("liegt ___ dem Tisch": auf, unter, neben) are retired
# - place explanations say what the preposition means ("„an“: an der Seite, nicht drin. So: am Bahnhof …"; Content::PrepWhy)
# The hand-written preposition sentences are reloaded with the same changes.
class PrepositionAlternativesAndPlaceExplanations < ActiveRecord::Migration[8.1]
  def up
    Grammar::Registry.reload!
    retired = updated = 0
    Exercise.where(source: "corpus").where("source_ref LIKE ?", "tatoeba:%:pp").where(status: %w[active candidate flagged]).find_each do |ex|
      kind = ex.gap["kind"].to_s
      answer = Array(ex.answers).first.to_s
      if Content::PrepEquivalents.ambiguous_place?(kind, answer)
        ex.update_columns(status: "retired", retired_at: Time.current)
        retired += 1
        next
      end
      changes = {}
      alts = Content::PrepEquivalents.alternatives(kind, answer, sentence: "#{ex.sentence_before} #{ex.sentence_after}")
      if (alts - Array(ex.answers)).any?
        changes[:answers] = (Array(ex.answers) + alts).uniq
        changes[:gap] = ex.gap.merge("alts" => (Array(ex.gap["alts"]) + alts).uniq)
      end
      changes[:trigger_text_de] = Content::PrepWhy.place(kind, answer) if kind.start_with?("ort_")
      next if changes.empty?

      ex.update_columns(**changes)
      updated += 1
    end
    say "corpus preposition sentences: #{updated} updated, #{retired} retired"
    say "seeds: #{Content::SeedLoader.load!.to_h}"
  end

  def down; end
end
