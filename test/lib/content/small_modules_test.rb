require "test_helper"

class Content::SmallModulesTest < ActiveSupport::TestCase
  test "ChipScrambler never returns the answer order for 2+ distinct chips, for many seeds" do
    chips = %w[der kleine Mann]
    200.times do |seed|
      out = Content::ChipScrambler.scramble(chips, seed: seed, answer_order: chips)
      assert_equal chips.sort, out.sort
      assert_not_equal chips, out, "seed #{seed}"
    end
    two = Content::ChipScrambler.scramble(%w[a b], seed: 1, answer_order: %w[a b])
    assert_equal %w[b a], two
  end

  test "ChipScrambler is deterministic, accepts string seeds, and leaves single or identical chips alone" do
    chips = %w[ein neu Auto]
    assert_equal Content::ChipScrambler.scramble(chips, seed: "ses_1:3"), Content::ChipScrambler.scramble(chips, seed: "ses_1:3")
    assert_equal %w[Mann], Content::ChipScrambler.scramble(%w[Mann], seed: 1)
    assert_equal %w[x x], Content::ChipScrambler.scramble(%w[x x], seed: 1)
  end

  test "Tier follows chip count, trap and frame level (A-19), clamped to 1..5" do
    assert_equal 1, Content::Tier.compute(chip_count: 1, trap: false, frame_cefr: "A1")
    assert_equal 1, Content::Tier.compute(chip_count: 2, trap: false, frame_cefr: "A2")
    assert_equal 2, Content::Tier.compute(chip_count: 3, trap: false, frame_cefr: "A1")
    assert_equal 3, Content::Tier.compute(chip_count: 4, trap: false, frame_cefr: "A1")
    assert_equal 4, Content::Tier.compute(chip_count: 4, trap: true, frame_cefr: "A1")
    assert_equal 3, Content::Tier.compute(chip_count: 3, trap: false, frame_cefr: "B1")
    assert_equal 5, Content::Tier.compute(chip_count: 9, trap: true, frame_cefr: "C1")
    assert_raises(KeyError) { Content::Tier.compute(chip_count: 3, trap: false, frame_cefr: "X9") }
  end

  test "Similarity: jaccard, trigram dice and the near-duplicate decision" do
    a = "Ich gebe dem neuen Kollegen ein Buch"
    assert_in_delta 1.0, Content::Similarity.jaccard(a, a.upcase)
    assert_in_delta 0.0, Content::Similarity.jaccard("Hund Katze", "Auto Haus")
    assert_equal 1.0, Content::Similarity.jaccard("", "")
    assert Content::Similarity.near_duplicate?(a, "Ich gebe dem neuen Kollegen ein Buch.")
    assert Content::Similarity.near_duplicate?(a, "Ich gebe dem neuen Kollegen ein Buchs", jaccard: 1.1, trigram_dice: 0.8)
    assert_not Content::Similarity.near_duplicate?(a, "Wir fahren morgen mit dem Zug nach Hamburg")
    assert_in_delta 1.0, Content::Similarity.dice_trigrams(a, a)
    assert_equal 0.0, Content::Similarity.dice_trigrams(a, "")
  end
end

class NegatedAdjectiveAuditTest < Minitest::Test
  GAP = { "type" => "np", "det" => { "type" => "neg" }, "adj" => [ "witzig" ], "noun" => "Spieleabend" }.freeze

  def test_negated_adjective_noun_needs_a_context_cue
    assert_equal "negated_adjective_without_cue", Content::TailAudit.negation_problem("Am Samstagabend beginnt schon um sieben. ___", GAP)
    assert_nil Content::TailAudit.negation_problem("Leider gibt es ___ am Samstag.", GAP)
    assert_nil Content::TailAudit.negation_problem("Ich habe ___.", GAP.merge("adj" => []))
  end
end
