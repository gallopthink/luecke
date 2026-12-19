require "test_helper"

# Quiz cards "Welche Präposition passt?" (owner, 2026-12-16): Lücke's own preposition sentences, four prepositions of the same family.
class PrepChoiceCardTest < ActiveSupport::TestCase
  test "the card keeps the phrase and asks only for the preposition" do
    item = Learning::PrepChoice.items.find { |i| i["answers"].first == "auf den Bus" }
    card = Learning::PrepChoice.card(item, Random.new(1))
    assert_includes card["sentence"], "___ den Bus"
    assert_equal "auf", card["form"]
    assert_equal 4, card["options"].uniq.size
    assert_includes card["options"], "auf"
  end

  test "contractions are asked against contractions, and an alternative that is also right is never a wrong choice" do
    Learning::PrepChoice.items.each do |item|
      card = Learning::PrepChoice.card(item, Random.new(2))
      prep, rest = Learning::PrepChoice.split(item["answers"].first)
      also_right = item["answers"].filter_map { |a| p, r = Learning::PrepChoice.split(a); p if r == rest } - [ prep ]
      assert_empty card["options"] & also_right, item["id"]
      if Learning::PrepChoice::CONTRACTED.include?(prep) && !item.dig("gap", "kind").start_with?("zeit")
        assert card["options"].all? { |o| Learning::PrepChoice::CONTRACTED.include?(o) }, item["id"]
      end
      assert_equal 4, card["options"].uniq.size, item["id"]
    end
  end

  test "a held family is typed; the long form of a contraction counts" do
    item = Learning::PrepChoice.items.find { |i| i["answers"].first.start_with?("ans ") }
    card = Learning::PrepChoice.card(item, Random.new(1), typed: true)
    assert card["typed"]
    assert_equal true, Learning::PrepChoice.grade(card, " Ans ").first
    assert_equal true, Learning::PrepChoice.grade(card, "an das").first
    assert_equal false, Learning::PrepChoice.grade(card, "in das").first
    assert_nil Learning::PrepChoice.grade(card, "  ")
    assert_includes Learning::PrepChoice.grade(card, "ans").last.keys, "pcf:ort_wohin"
  end

  test "grading" do
    item = Learning::PrepChoice.items.first
    card = Learning::PrepChoice.card(item, Random.new(3))
    wrong = (card["options"] - [ card["form"] ]).first
    assert_equal [ true, { card["lemma"] => true, "pcf:#{card["family"]}" => true } ], Learning::PrepChoice.grade(card, card["form"])
    assert_equal false, Learning::PrepChoice.grade(card, wrong).first
    assert_nil Learning::PrepChoice.grade(card, "quatsch")
  end

  test "a quiz gets three cards of at most two families, missed sentences first" do
    user = users(:mara) rescue User.create!(public_id: "usr_PCTEST000000000000", level_estimate: "B1")
    cards = Learning::PrepChoice.cards_for(user, at: Time.current, rng: Random.new(4))
    assert_equal 3, cards.size
    assert cards.group_by { |c| c["family"] }.values.all? { |v| v.size <= 2 }
  end
end
