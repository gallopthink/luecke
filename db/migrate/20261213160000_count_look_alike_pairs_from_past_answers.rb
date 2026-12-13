# The look-alike pairs (Learning::ContrastCards, 2026-12-13) start with the learner's history: every past sentence answer with an adjective
# ending of the other article type ("ein müde Mann") counts against its pair, every right answer of such a cell after that for it, in the
# order they were given. So the quiz brings the pairs that were missed most (owner: "ein müde Mann", 17 times) from the next drill on.
class CountLookAlikePairsFromPastAnswers < ActiveRecord::Migration[8.1]
  def up
    inflector = Grammar::Registry.current.inflector
    Attempt.where(counts_for_mastery: true).includes(:exercise).order(:answered_at, :id).find_each do |a|
      ex = a.exercise or next
      slot = Learning::AdjCards.adj_slot(ex) or next
      f = Array(Array(ex.token_info)[slot]&.dig("facets")).first or next
      pair = Learning::ContrastCards.key_for(f["decl"], f["case"], f["gn"]) or next
      user = a.user or next
      if a.correct
        Learning::WordTracker.record!(user, pair, true, at: a.answered_at, kind: "adj") if WordStat.exists?(user_id: a.user_id, kind: "adj", lemma: pair)
      else
        r = (Learning::ErrorCause.call(token_info: ex.token_info, raw_answer: a.raw_answer, inflector: inflector) rescue next)
        next unless r[:causes].any? { |c| c[:slot] == slot && c[:cause] == :declension }

        Learning::WordTracker.record!(user, pair, false, at: a.answered_at, kind: "adj")
      end
    end
    # pairs missed 3 times or more have never been practised side by side: due now, with no streak yet, so the next quiz brings them
    WordStat.where(kind: "adj").where("lemma LIKE 'pair:%'").where("wrong >= 3").update_all(due_at: Time.current, streak: 0, streak_started_on: nil)
  end

  def down
    WordStat.where(kind: "adj").where("lemma LIKE 'pair:%'").delete_all
  end
end
