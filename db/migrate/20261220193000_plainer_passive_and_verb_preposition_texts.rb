# Explanations a regular person can follow (owner, 2026-12-20: "Passiv im Perfekt … nach einem Partizip II steht das Partizip worden —
# this doesn't make sense to a regular human being"). The verb-preposition texts are built when read (Content::PrepVerbs).
class PlainerPassiveAndVerbPrepositionTexts < ActiveRecord::Migration[8.1]
  OLD = "Passiv im Perfekt (ist … gebaut worden): nach einem Partizip II steht das Partizip „worden“.".freeze
  NEW = "„Das Haus ist gebaut worden“ heißt: Jemand hat das Haus gebaut. In diesem Satz heißt es „worden“, nicht „geworden“. „geworden“ steht nur allein, ohne zweites Verb: Er ist Arzt geworden.".freeze

  def up
    say "passive explanations rewritten: #{Exercise.where(trigger_text_de: OLD).update_all(trigger_text_de: NEW)}"
  end

  def down; end
end
