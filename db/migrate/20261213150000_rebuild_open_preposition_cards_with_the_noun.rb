# Quizzes started before 2026-12-13 15:00 hold preposition cards with the article alone in the gap ("Mithilfe ___ Computers": the -s
# gives the Genitiv away). Their unanswered preposition cards get the new noun-in-the-gap form.
class RebuildOpenPrepositionCardsWithTheNoun < ActiveRecord::Migration[8.1]
  KEEP = %w[new retry check drill_kind case_slip].freeze

  def up
    WordDrill.where(status: "in_progress").find_each do |drill|
      cards = Array(drill.cards).map(&:dup)
      changed = false
      cards.each_with_index do |c, i|
        next unless i >= drill.position && c["format"] == "pron" && c["result"].nil? && Learning::PrepCards.prep?(c["lemma"])
        next if c["form"].to_s.include?(" ")

        fresh = Learning::PrepCards.card_for(c["lemma"], rng: Random.new(i)) or next
        cards[i] = fresh.merge(c.slice(*KEEP))
        changed = true
      end
      drill.update_columns(cards: cards) if changed
    end
  end

  def down; end
end
