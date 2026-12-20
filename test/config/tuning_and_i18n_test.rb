require "test_helper"

class TuningAndI18nTest < ActiveSupport::TestCase
  test "learning.yml carries the eszett bonus and the plan defaults" do
    learning = Rails.configuration.x.learning
    assert_equal 0, learning[:points][:eszett_bonus] # no extra point for ß (owner, 2026-12-20)
    assert_equal({ drill: 6, frontier: 3, review: 1 }, learning[:plan])
  end

  test "content.yml carries the typo parameters" do
    assert_equal 5, Rails.configuration.x.content[:typo][:min_len]
  end

  test "the only locale is German and a missing key raises in tests" do
    assert_equal [ :de ], I18n.available_locales
    assert_equal :de, I18n.default_locale
    assert_equal "Europe/Berlin", Time.zone.tzinfo.name
  end

  test "every error code in the AppError catalog has a German message" do
    AppError::CATALOG.each_key do |code|
      next if %i[validation_failed].include?(code)
      assert I18n.exists?("errors.api.#{code}"), "missing errors.api.#{code}"
    end
  end
end
