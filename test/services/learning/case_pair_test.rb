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
end
