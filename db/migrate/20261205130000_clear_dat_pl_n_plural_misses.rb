# A sentence like "mit schwarzen Haare" (the plural right, only the Dativ-Plural -n missing) was counted as a plural mistake of "Haar" in
# the word memory, so the drill showed plural cards the learner never got wrong. For every plural word stat, the misses that were only a
# missing -n are taken back; a word with no miss left is no longer drilled (Learning::WordDrillPlay.needed? wants wrong > 0).
class ClearDatPlNPluralMisses < ActiveRecord::Migration[8.1]
  def up
    WordStat.where(kind: "plural").where("wrong > 0").find_each do |stat|
      rows = Attempt.joins(:exercise, attempt_rule_contexts: :rule_context)
                    .where(user_id: stat.user_id, correct: false, exercises: { head_lemma: stat.lemma })
                    .where("rule_contexts.code LIKE 'NOUN.PL.%' AND attempt_rule_contexts.correct = ?", false)
                    .distinct.pluck("attempts.id")
      next if rows.empty?

      only_n = Attempt.where(id: rows).includes(:exercise).count { |a| Learning::RecordAttempt.plural_form_right?(a.exercise, a.raw_answer) }
      next if only_n.zero?

      wrong = [ stat.wrong - only_n, 0 ].max
      stat.update_columns(wrong: wrong, last_result: wrong.zero? ? true : stat.last_result)
    end
  end

  def down; end
end
