# "aufgrund des Regens" for "wegen des Regens", "anstatt" for "statt": same meaning, same Genitiv, accepted (owner, 2026-12-28: "I think
# this should have been accepted"). The seeds carry it in data/grammar/prep_seeds.yaml; the corpus sentences get it here.
class CausalPrepositionAlternatives < ActiveRecord::Migration[8.1]
  def up
    return unless table_exists?(:exercises)

    Content::SeedLoader.load!
    n = 0
    Exercise.where(status: "active").where("#{JsonSql.field("gap", "type")} = 'prep' AND #{JsonSql.field("gap", "kind")} = 'fest_gen'").find_each do |ex|
      answers = Array(ex.answers)
      alts = Content::PrepEquivalents.alternatives("fest_gen", answers.first) - answers
      next if alts.empty?

      ex.update_columns(answers: answers + alts)
      n += 1
    end
    say "fixed-case Genitiv sentences with an equivalent preposition: #{n}"
  end

  def down; end
end
