# Te-Ka-Mo-Lo is a tendency, not a rule with one right answer: "nach der Arbeit in die Kneipe mit Kollegen" is as good as "… mit Kollegen in
# die Kneipe" (owner, 2026-12-26, marked wrong). Its sentences leave circulation; the rule-context stays without sentences, so it is never
# served (the seeds are listed in data/grammar/retired_sentences.yaml, the corpus file no longer has them).
class RetireTekamolo < ActiveRecord::Migration[8.1]
  def up
    return unless table_exists?(:exercises)

    rc = RuleContext.find_by(code: "WO.MF.TEKAMOLO") or return
    n = Exercise.where(primary_rule_context_id: rc.id).where.not(status: "retired").update_all(status: "retired", retired_at: Time.current)
    say "retired #{n} Te-Ka-Mo-Lo sentences"
  end

  def down; end
end
