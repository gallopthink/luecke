# The word memory now reads WHY an answer was wrong from one matrix of likely causes (Learning::ErrorCause, owner 2026-12-07: "build a
# matrix where all reasonable wrong answers are connected to a likely cause"). Misses the older rules counted that the matrix puts under
# another cause are taken back: a case slip is not a gender miss, an adjective ending is not a miss of the noun, a missing Dativ -n is not
# a plural miss, a gender slip is not a case miss of the verb. Nothing is added: a miss only the matrix sees starts counting from now on.
class RecountWordMemoryWithTheCauseMatrix < ActiveRecord::Migration[8.1]
  def up
    inf = Grammar::Registry.current.inflector
    paradigms = inf.paradigms
    arcs = AttemptRuleContext.joins(:rule_context).where(correct: false)
                             .pluck(:attempt_id, "rule_contexts.code").group_by(&:first).transform_values { |l| l.map(&:last) }
    take = Hash.new(0)
    case_take = Hash.new { |h, k| h[k] = [] }
    Attempt.where(correct: false).joins(:exercise)
           .pluck(:id, :user_id, :raw_answer, :diagnosis, :answered_at, "exercises.head_lemma", "exercises.token_info", "exercises.trigger_key")
           .each do |id, user_id, raw, diagnosis, at, head, info, trigger|
      info = JSON.parse(info) if info.is_a?(String)
      r = (Learning::ErrorCause.call(token_info: info, raw_answer: raw, inflector: inf) rescue next)
      next if r[:causes].any? { |c| c[:cause] == :word_count }

      m = Learning::ErrorCause.memory(r)
      wrong_codes = arcs[id] || []
      if head.present?
        old_gender = Learning::GenderCheck.verdict(token_info: info, raw_answer: raw, correct: false, paradigms: paradigms) == :wrong
        take[[ user_id, "gender", head ]] += 1 if old_gender && !m[:gender] && !m[:maybe_gender]
        take[[ user_id, "plural", head ]] += 1 if wrong_codes.any? { |c| c.start_with?("NOUN.PL.") } && !m[:plural]
        ndecl = wrong_codes.any? { |c| c.start_with?("NOUN.NDECL.") }
        take[[ user_id, "word", head ]] += 1 if (ndecl && !m[:ndecl]) || (!ndecl && !m[:noun])
      end
      if trigger.to_s =~ /\A(verb|prep):(.+)\z/ && !m[:case] && Learning::CaseSlip.case_error?(diagnosis, info)
        case_take[[ user_id, $1, $2 ]] << at
      end
    end
    take.each { |(user_id, kind, lemma), n| lower(WordStat.find_by(user_id: user_id, kind: kind, lemma: lemma.to_s.first(80)), n) }
    case_take.each do |(user_id, kind, lemma), ats|
      stat = WordStat.find_by(user_id: user_id, kind: kind, lemma: lemma) or next
      lower(stat, ats.count { |t| t <= stat.created_at }) # verb / prep rows only ever saw the attempts up to their backfill
    end
  end

  def down; end

  def lower(stat, n)
    return if stat.nil? || n.zero? || stat.wrong.to_i.zero?

    left = [ stat.wrong - n, 0 ].max
    stat.update_columns(wrong: left, last_result: left.zero? ? true : stat.last_result)
  end
end
