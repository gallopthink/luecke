require "test_helper"

# Verb-order cards that do not all send the verb to the end (owner, 2026-12-13: "a bad case of Pavlov").
class VerbOrderTypesTest < ActiveSupport::TestCase
  V = Learning::VerbFinal

  def card(id) = V.card(V.item(id), {})

  test "denn keeps the verb second; sending it to the end is the slip" do
    assert_equal true, V.grade(card("k1"), "ich bin krank").first
    assert_equal [ false, "v2" ], V.grade(card("k1"), "ich krank bin").first(2)
  end

  test "deshalb: the verb right after it, then the subject" do
    assert_equal true, V.grade(card("x1"), "deshalb bin ich müde").first
    assert_equal [ false, "inv" ], V.grade(card("x1"), "ich bin müde").first(2)
  end

  test "subordinate clause first: the main clause starts with its verb, shown after the lead" do
    c = card("f1")
    assert_equal "Weil die Nacht kurz war,", c["lead"]
    assert_equal true, V.grade(c, "bin ich müde").first
    assert_equal [ false, "front" ], V.grade(c, "ich bin müde").first(2)
    assert_equal "Weil die Nacht kurz war, bin ich müde.", c["full"]
  end

  test "a drill mixes connectors, and the cards carry a decoy word" do
    types = (1..20).map { |s| V.cards_for(User.new, at: Time.current, rng: Random.new(s)) rescue [] }.flatten.map { |c| c["type"] }.uniq
    assert_equal "waren", card("w1")["decoy"]
    assert_operator types.size, :>=, 2, types.inspect
  end
end
