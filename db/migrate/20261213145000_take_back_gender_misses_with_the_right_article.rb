# "meinen gute Freund": the right article was picked, so the gender (and the case) were known; between 14:20 and 14:45 on 2026-12-13
# such a wrong ending counted as a gender miss of the noun. Taken back: it is the adjective's miss.
class TakeBackGenderMissesWithTheRightArticle < ActiveRecord::Migration[8.1]
  def up
    paradigms = Grammar::Registry.current.paradigms
    counts = Hash.new(0)
    WordDrill.where("updated_at > ?", Time.utc(2026, 12, 13)).find_each do |drill|
      Array(drill.cards).each do |c|
        next unless c["format"] == "adj" && c["result"] == false && c["det"].present? && c["noun"].present? && c["gn"] != "pl"
        next unless c["answer"].to_s.split.first.to_s.casecmp?(c["det"].to_s)

        i = c["adj_index"].to_i
        stem = c["form"].to_s.split[i].to_s.delete_suffix(c["ending"].to_s)
        ending = c["answer"].to_s.split[i].to_s.delete_prefix(stem)
        next unless (%w[m f n] - [ c["gn"] ]).any? { |gn| paradigms.adj_ending(c["decl"], c["case"], gn) == ending }

        counts[[ drill.user_id, c["noun"] ]] += 1
      end
    end
    counts.each do |(user_id, noun), n|
      stat = WordStat.find_by(user_id: user_id, kind: "gender", lemma: noun) or next
      next if stat.wrong.to_i.zero?

      before = stat.wrong
      left = [ before - n, 0 ].max
      stat.update_columns(wrong: left, last_result: left.zero? ? true : stat.last_result)
      say "gender #{noun}: wrong #{before} -> #{left}"
    end
  end

  def down; end
end
