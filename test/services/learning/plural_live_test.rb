require "test_helper"

# The plural practice skips nouns whose plural no live sentence uses (owner, 2026-12-19).
class PluralLiveTest < ActiveSupport::TestCase
  test "only plurals that a live sentence uses" do
    words = Learning::PluralWords.all.first(3)
    Exercise.where(status: "active").limit(1).first&.update_columns(sentence_after: "Hier sind #{words.first.plural}.")
    Learning::WordDrillPlay.reset_live_tokens!
    kept = Learning::WordDrillPlay.plural_in_sentences(words)
    assert_includes kept, words.first
    refute kept.any? { |w| !Learning::WordDrillPlay.live_tokens.include?(w.plural.downcase) }
  end
end
