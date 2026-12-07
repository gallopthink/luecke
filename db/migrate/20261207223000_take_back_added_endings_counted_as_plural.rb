# "einer Minuten" for "einer Minute": the -n was taken for a Genitiv/Dativ ending, not a plural (the article stayed singular). Such answers
# counted as plural misses of the noun; Learning::ErrorCause now calls them :ending_added. Those plural misses are taken back.
class TakeBackAddedEndingsCountedAsPlural < ActiveRecord::Migration[8.1]
  def up
    inf = Grammar::Registry.current.inflector
    counts = Hash.new(0)
    Attempt.where(correct: false).joins(:exercise).where.not(exercises: { head_lemma: nil })
           .pluck(:user_id, :raw_answer, "exercises.head_lemma", "exercises.token_info").each do |user_id, raw, head, info|
      info = JSON.parse(info) if info.is_a?(String)
      r = (Learning::ErrorCause.call(token_info: info, raw_answer: raw, inflector: inf) rescue next)
      counts[[ user_id, head ]] += 1 if r[:causes].any? { |c| c[:cause] == :ending_added }
    end
    counts.each do |(user_id, head), n|
      stat = WordStat.find_by(user_id: user_id, kind: "plural", lemma: head) or next
      next if stat.wrong.to_i.zero?

      left = [ stat.wrong - n, 0 ].max
      stat.update_columns(wrong: left, last_result: left.zero? ? true : stat.last_result)
    end
  end

  def down; end
end
