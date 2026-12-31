# The data-loading migrations after this one read the current taxonomy, which has C2 rule-contexts, but the level checks only allowed
# C2 from 20261220205000_allow_c2 on: a fresh or older database (Render, still on 2026-12-13) stopped at the first such load with
# "violates check constraint rule_contexts_cefr_check". Same change as AllowC2, run before those loads; harmless where it already ran.
require_relative "20261220205000_allow_c2"

class AllowC2BeforeDataLoads < ActiveRecord::Migration[8.1]
  def up = AllowC2.new.tap { |m| m.exec_migration(connection, :up) }

  def down; end
end
