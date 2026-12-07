# Past wrong answers are re-attributed with the cause matrix (Learning::CauseAttribution): a plural formed right with a missing Dativ -n
# counts as right for the plural rule, a noun or adjective that only follows the learner's own wrong article no longer counts against
# its rule. Then every learner's mastery is rebuilt from the attempts (Learning::MasteryRebuilder, the same fold as live), so the weak list
# shows real gaps (owner, 2026-12-07).
class AttributePastMistakesByCauseAndRebuildMastery < ActiveRecord::Migration[8.1]
  def up
    inf = Grammar::Registry.current.inflector
    users = Set.new
    Attempt.where(correct: false, counts_for_mastery: true).includes(:exercise, attempt_rule_contexts: :rule_context).find_each do |a|
      ex = a.exercise or next
      arcs = a.attempt_rule_contexts.to_a
      next if arcs.empty? || arcs.all?(&:correct)

      r = (Learning::ErrorCause.call(token_info: ex.token_info, raw_answer: a.raw_answer, inflector: inf) rescue next)
      next if r[:causes].empty? || r[:causes].any? { |c| c[:cause] == :word_count }

      rc_slots = ex.exercise_rule_contexts.includes(:rule_context).to_h { |e| [ e.rule_context.code, e.slots ] }
      outcomes = arcs.map { |arc| Learning::Attribution::Outcome.new(arc.rule_context.code, arc.correct, arc.weight) }
      adjusted = Learning::CauseAttribution.adjust(outcomes, rc_slots, r[:causes]).to_h { |o| [ o.rc_code, o ] }
      arcs.each do |arc|
        o = adjusted[arc.rule_context.code] or next
        next if o.correct == arc.correct && o.weight == arc.weight

        arc.update_columns(correct: o.correct, weight: o.weight)
        users << a.user_id
      end
    end
    User.where(id: users.to_a).find_each { |u| Learning::MasteryRebuilder.call(u) }
  end

  def down; end
end
