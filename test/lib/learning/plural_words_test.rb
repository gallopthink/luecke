require "test_helper"

class Learning::PluralWordsTest < ActiveSupport::TestCase
  RAW = { "nouns" => [
    { "lemma" => "Gast", "gender" => "m", "plural" => "Gäste", "cefr" => "A2" },
    { "lemma" => "Freundin", "gender" => "f", "plural" => "Freundinnen", "cefr" => "A1" },
    { "lemma" => "Lehrer", "gender" => "m", "plural" => "Lehrer", "cefr" => "A1" },
    { "lemma" => "Haus", "gender" => "n", "plural" => "Häuser", "cefr" => "A1" }
  ] }.freeze

  test "a plural card offers the real plural and three wrong plurals of other German patterns, never twice the same" do
    words = Learning::PluralWords.all(RAW)
    assert_equal 4, words.size
    words.each do |w|
      card = w.to_card(seed: 3)
      assert_equal "plural", card["format"]
      # three or four: a wrong plural a learner rules out at a glance (Lehrere) is left out (owner, 2026-12-13)
      assert_includes [ 3, 4 ], card["options"].size
      assert_equal card["options"].uniq, card["options"]
      assert_includes card["options"], w.plural
    end
    assert_includes Learning::PluralWords.distractors("Gast", "Gäste"), "Gaste"
    assert_includes Learning::PluralWords.distractors("Haus", "Häuser"), "Häuse"
    # umlaut x ending: neither gives the answer away
    assert_equal %w[Mantel Manteln Mäntel Mänteln], Learning::PluralWords.square("Mantel", "Mäntel").sort
    refute_includes Learning::PluralWords.distractors("Lehrer", "Lehrer"), "Lehrer"
    assert_equal "Häus", Learning::PluralWords.umlauted("Haus")
  end

  test "grading a plural card" do
    card = Learning::PluralWords.all(RAW).first.to_card
    assert_equal [ true, { "Gast" => true } ], Learning::WordDrillPlay.grade(card, "Gäste")
    wrong = (card["options"] - [ "Gäste" ]).first
    assert_equal [ false, { "Gast" => false } ], Learning::WordDrillPlay.grade(card, wrong)
    assert_nil Learning::WordDrillPlay.grade(card, "Gästen")
  end

  test "nouns ending in -e never get an -eer plural on the card" do
    %w[Reise Mühe Lampe].each do |lemma|
      list = Learning::PluralWords.distractors(lemma, "#{lemma}n")
      refute list.any? { |f| f.end_with?("eer") }, list.inspect
      assert_includes list, "#{lemma}r"
    end
  end

  test "a missing Dativ-Plural -n is not a wrong plural for the word memory" do
    ex = Struct.new(:token_info, :answers).new(
      [ { "role" => "adj", "form" => "schwarzen" }, { "role" => "noun", "form" => "Haaren", "facets" => [ { "phenomenon" => "dat_pl_n" } ] } ],
      [ "schwarzen Haaren" ]
    )
    assert Learning::RecordAttempt.plural_form_right?(ex, "schwarzen Haare")
    refute Learning::RecordAttempt.plural_form_right?(ex, "schwarzen Haar")
    refute Learning::RecordAttempt.plural_form_right?(Struct.new(:token_info, :answers).new([ { "role" => "noun", "form" => "Häuser" } ], [ "Häuser" ]), "Haus")
  end
end
