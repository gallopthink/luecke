require "test_helper"

# Case look-alikes of one article type (screened from the owner's record, 2026-12-13) and the solo cards that follow a right pair.
class CasePairTest < ActiveSupport::TestCase
  C = Learning::ContrastCards

  test "an ending of the other case of the same article type finds its case pair" do
    assert_equal "pair:weak-weak:nom+dat:f", C.case_pair_key("weak", "dat", "f", "e")   # der neue Kollegin
    assert_equal "pair:weak-weak:akk+dat:f", C.case_pair_key("weak", "akk", "f", "en")  # die neuen Kollegin
    assert_equal "pair:strong-strong:nom+akk:m", C.case_pair_key("strong", "akk", "m", "er") # kalter Kaffee for the Akkusativ
    assert_equal "pair:strong-strong:dat+gen:pl", C.case_pair_key("strong", "dat", "pl", "er")
    assert_nil C.case_pair_key("weak", "dat", "m", "e")
    assert_equal({ decls: %w[strong strong], case: "nom", cases: %w[nom akk], gn: "m" }, C.parse("pair:strong-strong:nom+akk:m"))
  end

  test "the genitive plural pair has no 'vieler': wegen hoher Preise" do
    assert_equal "", C::QUANT["gen"]
  end

  test "von neuen Mitbewohner: only the ending differs, so no case slip; the ending is read (owner, 2026-12-13)" do
    card = { "format" => "adj", "decl" => "strong", "case" => "dat", "gn" => "m", "form" => "neuem Mitbewohner", "ending" => "em", "adj_index" => 0,
             "trigger" => "prep:von", "noun" => "Mitbewohner", "phrase_cases" => { "neuem Mitbewohner" => "dat", "neuen Mitbewohner" => "akk" } }
    assert_nil Learning::AdjCards.case_slip(card, "neuen Mitbewohner")
    assert Learning::AdjCards.hypotheses(card, "neuen Mitbewohner").key?(:decl)
    assert_equal "adj", Learning::AdjCards.focus(card, "neuen Mitbewohner").first
  end
end
