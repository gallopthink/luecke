# Preposition gaps stored before the plain-determiner chips (Grammar::Inflector#rest_chip) still showed the declined article
# ("mit der Zeitung": chip "der"; owner, 2026-12-20: "you already conjugate the determinant in dativ for mit"). Recomputes their chips.
class RechipPrepGaps < ActiveRecord::Migration[8.1]
  def up
    return unless table_exists?(:exercises)

    inflector = Grammar::Registry.current.inflector
    rechip = Content::Rechip.new
    Exercise.where("#{JsonSql.field("gap", "type")} = 'prep'").find_each do |ex|
      fresh = inflector.inflect(ex.gap, trap: false).chips
      old = Array(ex.chips)
      next if old == fresh

      ex.update_columns(chips: fresh)
      rechip.send(:rename_orders, ex, old, fresh)
    rescue Grammar::InflectionError
      next
    end
  end

  def down; end
end
