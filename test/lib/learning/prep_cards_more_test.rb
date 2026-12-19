require "test_helper"

# Rare prepositions have enough sentences of their own, and the correction of a case card shows a different one each time
# (owner, 2026-12-19: "its always gemäß dem Vertrag?").
class Learning::PrepCardsMoreTest < ActiveSupport::TestCase
  test "every preposition has at least nine sentences (own and corpus), each one of its own a working card" do
    Learning::PrepCards::TEMPLATES.each do |prep, list|
      assert_operator list.size + Learning::PrepCards.corpus.fetch(prep, []).size, :>=, 9, prep
      list.each_index do |i|
        card = Learning::PrepCards.card_for(prep, rng: Random.new(i))
        assert card, prep
        assert_equal 4, card["options"].uniq.size, "#{prep}: #{card["sentence"]}"
      end
    end
  end

  test "examples vary" do
    seen = (1..20).map { |i| Learning::PrepCards.example("gemäß", rng: Random.new(i)) }.uniq
    assert_operator seen.size, :>=, 5
    assert seen.all? { |s| !s.include?("___") }
  end
end
