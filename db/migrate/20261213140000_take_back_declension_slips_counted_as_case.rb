# "einige frischen Produkte" (verkaufen), "mehrere nachhaltigen Projekte" (für): the -en of "die frischen Produkte" is also the
# Dativ plural ending, so before 2026-12-13 the drill counted these as a case miss of the verb / preposition. They are declension
# slips (einige/viele/mehrere read like an article); the case misses are taken back.
class TakeBackDeclensionSlipsCountedAsCase < ActiveRecord::Migration[8.1]
  def up
    paradigms = Grammar::Registry.current.paradigms
    counts = Hash.new(0)
    WordDrill.find_each do |drill|
      Array(drill.cards).each do |c|
        next unless c["format"] == "adj" && c["result"] == false && c["trigger"].present? && c["answer"].present?

        kind, lemma = c["trigger"].split(":", 2)
        next unless %w[verb prep].include?(kind)

        stem = c["form"].to_s.delete_suffix(c["ending"].to_s)
        ending = c["answer"].to_s.delete_prefix(stem)
        declension = (%w[strong weak mixed] - [ c["decl"].to_s ]).any? { |d| paradigms.adj_ending(d, c["case"], c["gn"]) == ending }
        other_case = (%w[nom akk dat gen] - [ c["case"] ]).any? { |k| paradigms.adj_ending(c["decl"], k, c["gn"]) == ending }
        other_gender = c["gn"] != "pl" && (%w[m f n] - [ c["gn"] ]).any? { |gn| paradigms.adj_ending(c["decl"], c["case"], gn) == ending }
        next unless declension && other_case && !other_gender # the old code recorded exactly these as a case miss

        counts[[ drill.user_id, kind, lemma ]] += 1
      end
    end
    counts.each do |(user_id, kind, lemma), n|
      stat = WordStat.find_by(user_id: user_id, kind: kind, lemma: lemma) or next
      next if stat.wrong.to_i.zero?

      before = stat.wrong
      left = [ before - n, 0 ].max
      stat.update_columns(wrong: left, last_result: left.zero? ? true : stat.last_result)
      say "#{kind}:#{lemma} wrong #{before} -> #{left}"
    end
  end

  def down; end
end
