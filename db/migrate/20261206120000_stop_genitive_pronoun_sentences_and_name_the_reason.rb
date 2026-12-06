# 1. Genitiv personal pronouns ("Wir gedenken seiner mit Respekt") are elevated, rare German; the learner has more fundamental things to
#    practise (owner, 2026-12-06). Their frames and seeds are gone from data/grammar; this retires the sentences already in the pool.
# 2. The reasons of the indefinite-pronoun sentences name the word that asks for the case ("Wem wird schwindelig?", "„mit“ verlangt den
#    Dativ") instead of "Braucht der Satz einen Dativ …" (owner, 2026-12-06: "this is no explanation"). The seed loader had written the
#    generic seed texts over the frame texts; both files now say the same, and the rows get it here.
class StopGenitivePronounSentencesAndNameTheReason < ActiveRecord::Migration[8.1]
  def up
    rc = RuleContext.find_by(code: "PRON.PERS.GEN.ALL")
    Exercise.where(primary_rule_context_id: rc.id).where.not(status: "retired").update_all(status: "retired", retired_at: Time.current) if rc
    Exercise.where("frame_id LIKE 'pron.gen.%'").where.not(status: "retired").update_all(status: "retired", retired_at: Time.current)

    texts = {}
    %w[frames seed_sentences].each do |name|
      Array(Grammar::Data.load(name)[name == "frames" ? "frames" : "sentences"]).each do |row|
        t = row.dig("trigger", "text_de") or next
        next unless row.dig("trigger", "id") == "indefinitpronomen"

        texts[[ name, row["id"] ]] = t
        texts[[ "frame", row["frame"] ]] = t if name == "seed_sentences" && row["frame"]
      end
    end
    Exercise.where(trigger_key: "construction:indefinitpronomen").where.not(status: "retired").find_each do |ex|
      t = texts[[ "seed_sentences", ex.source_ref ]] || texts[[ "frames", ex.frame_id ]] || texts[[ "frame", ex.frame_id ]] or next
      ex.update_columns(trigger_text_de: t[0, 200]) if ex.trigger_text_de != t[0, 200]
    end
  end

  def down; end
end
