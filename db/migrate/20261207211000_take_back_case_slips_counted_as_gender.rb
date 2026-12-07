# "der Patient" for "des Patienten" counted as a gender miss (der = feminine Genitiv), though "der" is the masculine Nominativ: a case slip.
# Learning::GenderCheck now ignores an article that is a form of the right gender in another case; the misses it caused are taken back.
class TakeBackCaseSlipsCountedAsGender < ActiveRecord::Migration[8.1]
  def up
    paradigms = Grammar::Registry.current.paradigms
    gc = Learning::GenderCheck
    counts = Hash.new(0)
    Attempt.where(correct: false).joins(:exercise).where.not(exercises: { head_lemma: nil })
           .pluck(:user_id, :raw_answer, "exercises.head_lemma", "exercises.token_info").each do |user_id, raw, head, info|
      info = JSON.parse(info) if info.is_a?(String)
      det = Array(info).find { |t| t["role"] == "det" } or next
      facet = Array(det["facets"]).first or next
      expected = facet["gn"]
      next unless gc::GENDERS.include?(expected)

      typed = raw.to_s.strip.split.first.to_s.downcase
      matching = gc::GENDERS.select { |gn| gc.forms(paradigms, facet, det["lemma"], gn).include?(typed) }
      next if matching.empty? || matching.include?(expected) || gc.bare_ein_word?(typed, det["form"]) || gc.cut_short?(typed, det["form"])
      next unless %w[nom akk dat gen].any? { |k| gc.forms(paradigms, facet.merge("case" => k), det["lemma"], expected).include?(typed) }

      counts[[ user_id, head ]] += 1
    end
    counts.each do |(user_id, head), n|
      stat = WordStat.find_by(user_id: user_id, kind: "gender", lemma: head) or next
      next if stat.wrong.to_i.zero?

      left = [ stat.wrong - n, 0 ].max
      stat.update_columns(wrong: left, last_result: left.zero? ? true : stat.last_result)
    end
  end

  def down; end
end
