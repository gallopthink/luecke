# Development data only: a Turbo hover preload marked the B2 celebration as shown before it was ever seen (fixed in LevelUpsController).
# Learners whose celebrated level equals their current level since today get it once more. Does nothing outside development.
class RearmLevelUpCelebrationInDevelopment < ActiveRecord::Migration[8.1]
  LEVELS = %w[A1 A2 B1 B2 C1].freeze

  def up
    return unless Rails.env.development?

    select_rows("SELECT id, celebrated_level FROM users WHERE celebrated_level IS NOT NULL AND celebrated_level = level_estimate AND updated_at >= '2026-11-29'").each do |id, level|
      i = LEVELS.index(level)
      next unless i&.positive?

      execute("UPDATE users SET celebrated_level = #{quote(LEVELS[i - 1])} WHERE id = #{id.to_i}")
    end
  end

  def down; end
end
