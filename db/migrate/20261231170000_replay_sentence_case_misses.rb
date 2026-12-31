# Sentence answers on verb / preposition sentences never reached the verb / preposition memory (only a one-time backfill did). Replays
# those answered after each word's last update, by the rules of Learning::RecordAttempt#track_case_word, so "begleiten" (missed four
# times in sentences since 12-18) is due again.
class ReplaySentenceCaseMisses < ActiveRecord::Migration[8.1]
  def up
    inflector = Grammar::Registry.current.inflector
    WordStat.where(kind: %w[verb prep]).find_each do |stat|
      rows = Attempt.where(user_id: stat.user_id, counts_for_mastery: true).where("attempts.answered_at > ?", stat.last_seen_at || stat.updated_at)
                    .joins(:exercise).where(exercises: { trigger_key: "#{stat.kind}:#{stat.lemma}" })
                    .order(:answered_at, :id).pluck(:correct, :answered_at, "exercises.gap", "exercises.token_info", :raw_answer)
      rows.each do |correct, at, gap, token_info, raw|
        token_info = JSON.parse(token_info) if token_info.is_a?(String)
        gap = JSON.parse(gap) if gap.is_a?(String)
        next if correct && Content::CaseEvidence.ambiguous?(gap, inflector)
        next if !correct && !Learning::CaseSlip.case_error?(nil, token_info, raw_answer: raw, inflector: inflector)

        stat.assign_attributes(Learning::WordMemory.update(stat, correct: correct, on: at.to_date, at: at, kind: stat.kind))
      end
      stat.save! if stat.changed?
    end
  end

  def down; end
end
