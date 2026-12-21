# C2, the top of the scale (owner, 2026-12-20: "this needs to go up to C2"): the level checks on exercises, rule-contexts and users accept it.
class AllowC2 < ActiveRecord::Migration[8.1]
  TABLES = { exercises: [ "cefr", "exercises_cefr_check" ], rule_contexts: [ "cefr", "rule_contexts_cefr_check" ],
             users: [ "level_estimate", "users_level_estimate_check" ] }.freeze

  def up
    TABLES.each do |table, (col, name)|
      next unless table_exists?(table)

      remove_check_constraint table, name: name if check_constraint_exists?(table, name: name)
      cond = col == "level_estimate" ? "level_estimate IS NULL OR level_estimate IN ('A1','A2','B1','B2','C1','C2')" : "#{col} IN ('A1','A2','B1','B2','C1','C2')"
      add_check_constraint table, cond, name: name
    end
  end

  def down; end
end
