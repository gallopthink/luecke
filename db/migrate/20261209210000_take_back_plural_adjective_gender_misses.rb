# "viele günstigen Brötchen", "zwei neuen Mitarbeiter": before 2026-12-09 an adjective card with a plural noun could count a gender miss
# (the picked -en is also a masculine ending). A plural noun shows no gender, so those misses are taken back (owner: "just got Brötchen,
# which I know is neutral").
class TakeBackPluralAdjectiveGenderMisses < ActiveRecord::Migration[8.1]
  def up
    paradigms = Grammar::Registry.current.paradigms
    counts = Hash.new(0)
    WordDrill.find_each do |drill|
      Array(drill.cards).each do |c|
        next unless c["format"] == "adj" && c["gn"] == "pl" && c["result"] == false && c["noun"].present? && c["answer"].present?

        stem = c["form"].to_s.delete_suffix(c["ending"].to_s)
        ending = c["answer"].to_s.delete_prefix(stem)
        next unless %w[m f n].any? { |gn| paradigms.adj_ending(c["decl"], c["case"], gn) == ending }

        counts[[ drill.user_id, c["noun"] ]] += 1
      end
    end
    counts.each do |(user_id, noun), n|
      stat = WordStat.find_by(user_id: user_id, kind: "gender", lemma: noun) or next
      next if stat.wrong.to_i.zero?

      left = [ stat.wrong - n, 0 ].max
      stat.update_columns(wrong: left, last_result: left.zero? ? true : stat.last_result)
    end
  end

  def down; end
end
