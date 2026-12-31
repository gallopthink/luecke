# "dass ich habe absagen müssen" (two infinitives in a subordinate clause) moves from WO.INF.ERSATZ (B2) to its own WO.NS.ERSATZ (C1):
# correct standard German, but rare outside careful writing (owner, 2026-12-31: "sounds off" -> "move to a higher level").
class NsErsatzToC1 < ActiveRecord::Migration[8.1]
  SUB = Content::Corpus::OrderImporter::NS_ERSATZ_SUB

  def up
    return unless table_exists?(:exercises)

    Grammar::Registry.reload!
    Content::RuleContextSync.call
    Content::SeedLoader.load!
    old = RuleContext.find_by(code: "WO.INF.ERSATZ") or return
    new = RuleContext.find_by(code: "WO.NS.ERSATZ") or return
    why = Content::Corpus::OrderImporter::WHY.fetch("ns_ersatz").call(nil)
    n = 0
    Exercise.where(primary_rule_context_id: old.id).where.not(source: "seed").find_each do |ex|
      next unless SUB.include?(ex.sentence_before.to_s.split.last.to_s.downcase)

      gap = ex.gap.merge("kind" => "ns_ersatz")
      ex.update_columns(primary_rule_context_id: new.id, gap: gap, cefr: "C1", trigger_text_de: why)
      ExerciseRuleContext.where(exercise_id: ex.id, rule_context_id: old.id).update_all(rule_context_id: new.id)
      n += 1
    end
    say "moved #{n} corpus sentences to WO.NS.ERSATZ"
  end

  def down; end
end
