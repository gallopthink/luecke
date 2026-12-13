# Quizzes started before the phrase cards (2026-12-13) still hold one-word adjective cards whose article or noun gives the case away
# ("Infolge ___ Stresses"). Their unanswered adjective cards are rebuilt with the new phrase gap; answered ones stay as they were.
class RebuildOpenAdjectiveCardsAsPhrases < ActiveRecord::Migration[8.1]
  KEEP = %w[new retry check drill_kind].freeze

  def up
    WordDrill.where(status: "in_progress").find_each do |drill|
      cards = Array(drill.cards).map(&:dup)
      changed = false
      cards.each_with_index do |c, i|
        next unless i >= drill.position && c["format"] == "adj" && c["result"].nil? && !c.key?("adj_index")

        fresh = Learning::AdjCards.card_for(c["lemma"]) || Learning::AdjCards.sibling_for(c["lemma"], rng: Random.new(i))
        next unless fresh

        cards[i] = fresh.merge(c.slice(*KEEP)).merge("lemma" => c["lemma"])
        changed = true
      end
      drill.update_columns(cards: cards) if changed
    end
  end

  def down; end
end
