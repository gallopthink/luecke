# "Ohne „wenn“: hätte ich Zeit, …": the lead gave the exercise away (owner, 2026-12-31: "figuring that out is part of the exercise"). The
# condition now opens the sentence with nothing before it.
class OpeningConditionsWithoutLead < ActiveRecord::Migration[8.1]
  def up
    return unless table_exists?(:exercises)

    n = Exercise.where(sentence_before: "Ohne „wenn“:").update_all(sentence_before: "")
    say "conditions without lead: #{n}"
  end

  def down; end
end
