require "test_helper"

# lib/learning is pure: no Rails, ActiveRecord or I/O beyond the explicit file loaders.
class Learning::PurityTest < ActiveSupport::TestCase
  FORBIDDEN = /\b(ActiveRecord|ApplicationRecord|ActiveSupport|Rails\.|Time\.current|Time\.zone|\.days\b|\.hours\b|User\b|Attempt\b)/

  test "lib/learning does not reference Rails or models" do
    offenders = Dir[Rails.root.join("lib/learning/**/*.rb")].flat_map do |f|
      File.readlines(f).each_with_index.filter_map { |l, i| "#{f}:#{i + 1}: #{l.strip}" if l.sub(/#.*/, "").match?(FORBIDDEN) }
    end
    assert_empty offenders
  end
end
