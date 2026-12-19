# The word-order rule for the middle of the sentence was stated as always "Akkusativ vor Dativ" (owner, 2026-12-19: "I'm pretty sure I
# already saw cases where the Dativ comes before the Akkusativ"): that holds for two pronouns only. Two nouns: Dativ first; a pronoun
# before a noun whatever its case.
class ClearerMittelfeldRule < ActiveRecord::Migration[8.1]
  OLD = "In der Mitte: Pronomen zuerst (Akkusativ vor Dativ), dann Zeit, Art, Ort.".freeze
  NEW = "Zwei Pronomen: Akkusativ vor Dativ (Ich gebe es dir). Zwei Nomen: Dativ vor Akkusativ (Ich gebe dem Kind das Buch). Pronomen vor Nomen (Ich gebe ihm das Buch). Danach Zeit, Art, Ort.".freeze

  def up
    n = Exercise.where(trigger_text_de: OLD).update_all(trigger_text_de: NEW)
    say "word-order explanations rewritten: #{n}"
  end

  def down; end
end
