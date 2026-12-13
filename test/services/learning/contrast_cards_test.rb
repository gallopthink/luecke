require "test_helper"

# Look-alike endings side by side (owner, 2026-12-13: "ein müde Mann": the der-ending after ein).
class Learning::ContrastCardsTest < ActiveSupport::TestCase
  C = Learning::ContrastCards

  test "a pair exists only where the endings differ" do
    assert_equal "mixed", C.twin_decl("weak", "nom", "m")     # der müde / ein müder
    assert_nil C.twin_decl("weak", "akk", "m")                 # den neuen / einen neuen: the same
    assert_equal "strong", C.twin_decl("weak", "akk", "pl")   # die alten / viele alte
    assert_equal "pair:mixed-weak:nom:m", C.key_for("mixed", "nom", "m")
  end

  test "the correction names the look-alike" do
    card = { "form" => "ein müder Mann", "decl" => "mixed", "case" => "nom", "gn" => "m", "ending" => "er", "adj_index" => 1, "det" => "ein" }
    assert_equal [ "ein müder Mann", "der müde Mann", "mixed-weak" ], C.contrast_for(card)
  end

  test "ein müde Mann sends the quiz to the pair; both picks are graded" do
    card = { "lemma" => "ex:a:1", "form" => "ein müder Mann", "decl" => "mixed", "case" => "nom", "gn" => "m", "ending" => "er",
             "adj_index" => 1, "det" => "ein", "phrase_cases" => { "ein müder Mann" => "nom", "ein müde Mann" => "nom" } }
    assert_equal [ "adj", "pair:mixed-weak:nom:m" ], Learning::AdjCards.focus(card, "ein müde Mann")
    pair = { "lines" => [ { "form" => "müder", "options" => %w[müde müden müder müdes] }, { "form" => "müde", "options" => %w[müde müden müder müdes] } ] }
    assert_equal [ true, [ true, true ] ], C.grade(pair, "müder|müde")
    assert_equal [ false, [ true, false ] ], C.grade(pair, "müder|müder")
    assert_nil C.grade(pair, "müder")
  end
end
