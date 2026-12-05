# The word memory counted mistakes under the wrong heading (owner, 2026-12-05: "hunt for other such mistakes"). This takes them back:
#   verb / prep   a wrong answer whose case was right ("mit einfachen Wörter", "diesen Arbeit") was a miss of the verb / preposition
#                 (Learning::CaseSlip); those rows were written once, by WordTracker.backfill_case!
#   gender        "mein Neffe" for "meinen Neffen": the missing ending was read as "Neffe is neuter" (Learning::GenderCheck.bare_ein_word?)
#   word          "mein ehrliche Nachbar": an adjective slip was a miss of the noun (RecordAttempt#noun_right?)
# A word left without a miss is no longer drilled. Due dates move to the start of their day (Learning::WordMemory.update).
class TakeBackMissesCountedUnderTheWrongWord < ActiveRecord::Migration[8.1]
  def up
    paradigms = Grammar::Registry.current.paradigms
    wrong = Attempt.where(correct: false, counts_for_mastery: true).joins(:exercise)
                   .pluck(:user_id, :answered_at, :raw_answer, :diagnosis, "exercises.trigger_key", "exercises.head_lemma", "exercises.token_info", "attempts.id")
    ndecl_ids = AttemptRuleContext.joins(:rule_context).where("rule_contexts.code LIKE 'NOUN.NDECL.%'").distinct.pluck(:attempt_id).to_set
    take = Hash.new(0) # [user, kind, lemma] => [answered_at...]
    times = Hash.new { |h, k| h[k] = [] }
    wrong.each do |user_id, at, raw, diagnosis, trigger, head, info, id|
      info = JSON.parse(info) if info.is_a?(String)
      d = diagnosis.is_a?(String) ? (JSON.parse(diagnosis) rescue nil) : diagnosis
      if trigger.to_s =~ /\A(verb|prep):(.+)\z/ && !Learning::CaseSlip.case_error?(d, info)
        times[[ user_id, $1, $2 ]] << at
      end
      next if head.blank?

      if old_gender_wrong?(info, raw, paradigms) && Learning::GenderCheck.verdict(token_info: info, raw_answer: raw, correct: false, paradigms: paradigms).nil?
        times[[ user_id, "gender", head ]] << at
      end
      errors = Array(d.to_h["errors"]) if d.respond_to?(:to_h)
      times[[ user_id, "word", head ]] << at if !ndecl_ids.include?(id) && errors.present? && errors.none? { |e| e["role"].to_s == "noun" }
    end

    times.each do |(user_id, kind, lemma), ats|
      stat = WordStat.find_by(user_id: user_id, kind: kind, lemma: lemma.to_s.first(80)) or next
      # verb / prep rows only ever saw the attempts up to their backfill; later sentence answers never touched them
      n = kind.in?(%w[verb prep]) ? ats.count { |t| t <= stat.created_at } : ats.size
      next if n.zero? || stat.wrong.to_i.zero?

      left = [ stat.wrong - n, 0 ].max
      stat.update_columns(wrong: left, last_result: left.zero? ? true : stat.last_result)
    end

    WordStat.where(last_result: true).where.not(due_at: nil).find_each do |stat|
      due = stat.due_at.in_time_zone.beginning_of_day
      # missed and then right again on the day of its last answer: the same-day look (Learning::WordMemory.next_due)
      seen = stat.last_seen_at&.in_time_zone
      if stat.streak.to_i == 1 && stat.wrong.to_i.positive? && seen && stat.last_correct_on == seen.to_date && seen > 1.day.ago
        due = [ seen + Learning::WordMemory::SAME_DAY_HOURS * 3600, due ].min
      end
      stat.update_columns(due_at: due) if due < stat.due_at
    end
  end

  def down; end

  # GenderCheck as it was before the bare ein-word exception
  def old_gender_wrong?(info, raw, paradigms)
    det = Array(info).find { |t| t["role"] == "det" } or return false
    facet = Array(det["facets"]).first or return false
    expected = facet["gn"]
    return false unless Learning::GenderCheck::GENDERS.include?(expected)

    typed = raw.to_s.strip.split.first.to_s.downcase
    return false if typed.empty?

    matching = Learning::GenderCheck::GENDERS.select { |gn| Learning::GenderCheck.forms(paradigms, facet, det["lemma"], gn).include?(typed) }
    !(matching.empty? || matching.include?(expected))
  end
end
