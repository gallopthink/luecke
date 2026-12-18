# The explanation of the da-/wo-word exercises from the corpus was not understandable ("Für eine Sache steht da- oder wo- + Präposition")
# (owner, 2026-12-18): rewritten, e.g. "„darüber“ = „über“ + eine Sache, die schon genannt ist (nicht „über es“ oder „über das“) …".
class ClearerPronominalAdverbExplanations < ActiveRecord::Migration[8.1]
  def up
    Exercise.where(source: "corpus").where("source_ref LIKE ?", "tatoeba:%:pp").where(trigger_key: "construction:praep_da").find_each do |ex|
      word = Array(ex.answers).first.to_s
      ex.update_columns(trigger_text_de: Content::Corpus::PrepImporter.pronominal_why(word)) if word.present?
    end
  end

  def down; end
end
