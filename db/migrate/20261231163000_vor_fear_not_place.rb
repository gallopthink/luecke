# "Angst vor dem Tod", "sich vor der Polizei verstecken", "sicher vor einem Angriff": vor is not a place there, it names what one fears or
# hides from, always Dativ. These corpus sentences were filed as "Wo?" (PREP.ORT.WO) with a place explanation (owner, 2026-12-31: "I
# still don't understand what vor is for"). They move to verb/noun + preposition (PREP.VERB.DAT) with the right explanation.
class VorFearNotPlace < ActiveRecord::Migration[8.1]
  FEAR = /versteck|schütz|flieh|floh|rett|warn|Angst|fürcht|Respekt|sicher/i
  WHY = "„vor“ nennt hier, wovor man Angst hat, sich versteckt oder sicher ist: Angst vor dem Hund, sich vor jemandem verstecken, sicher vor Gefahr. Kein Ort: Es steht immer im Dativ.".freeze

  def up
    return unless table_exists?(:exercises)

    rc = RuleContext.find_by(code: "PREP.VERB.DAT") or return
    n = 0
    Exercise.where(status: "active").where("source_ref LIKE 'tatoeba:%' AND #{JsonSql.field("gap", "type")} = 'prep' AND #{JsonSql.field("gap", "prep")} = 'vor' AND #{JsonSql.field("gap", "kind")} LIKE 'ort_%'").find_each do |ex|
      text = "#{ex.sentence_before} #{ex.sentence_after}"
      if text.include?("Ruhe")
        ex.update_columns(status: "retired", retired_at: Time.current)
        next
      end
      next unless text.match?(FEAR)

      old = ex.primary_rule_context_id
      ex.update_columns(gap: ex.gap.merge("kind" => "verb_dat"), primary_rule_context_id: rc.id, trigger_text_de: WHY)
      ExerciseRuleContext.where(exercise_id: ex.id, rule_context_id: old).update_all(rule_context_id: rc.id)
      n += 1
    end
    say "vor + fear/protection moved to PREP.VERB.DAT: #{n}"
  end

  def down; end
end
