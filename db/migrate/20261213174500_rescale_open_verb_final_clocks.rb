# The verb-final clock now follows the learner's own typing pace (Learning::VerbFinal.typing_cps; owner, 2026-12-13: "the time is too
# tight, I'm a quick typer"). Open clauses of running quizzes get the new time.
class RescaleOpenVerbFinalClocks < ActiveRecord::Migration[8.1]
  def up
    WordDrill.where(status: "in_progress").find_each do |drill|
      cards = Array(drill.cards).map(&:dup)
      next unless cards.any? { |c| c["format"] == "vfinal" && c["result"].nil? && c["seconds"] }

      stats = Learning::VerbFinal.level_stats(drill.user)
      cps = Learning::VerbFinal.typing_cps(drill.user)
      cards.each do |c|
        next unless c["format"] == "vfinal" && c["result"].nil? && c["seconds"]

        item = Learning::VerbFinal.item(c["lemma"].to_s.delete_prefix("vf:")) or next
        c["seconds"] = Learning::VerbFinal.seconds_for(item, stats["level:#{item["level"]}"], cps)
      end
      drill.update_columns(cards: cards)
    end
  end

  def down; end
end
