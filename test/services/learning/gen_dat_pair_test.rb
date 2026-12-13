require "test_helper"

# Genitive m/n without article (kalten Wassers) is the exception to "no article -> the article's ending"; a wrong -em/-es there brings a
# pair card against the dative (mit kaltem Wasser) (owner, 2026-12-13).
class GenDatPairTest < ActiveSupport::TestCase
  C = Learning::ContrastCards

  test "the genitive m/n cell without article has its own pair key, the others keep theirs" do
    assert_equal "pair:strong-strong:gen:n", C.key_for("strong", "gen", "n")
    assert_equal "pair:strong-strong:gen:m", C.key_for("strong", "gen", "m")
    assert_nil C.key_for("strong", "gen", "f")&.then { |k| k if k.include?("strong-strong") }
  end

  test "a wrong -em on a genitive card practises the pair; the comparison names the dative" do
    card = { "decl" => "strong", "case" => "gen", "gn" => "n", "form" => "kalten Wassers", "ending" => "en", "adj_index" => 0, "noun" => "Wasser" }
    assert_equal [ "adj", "pair:strong-strong:gen:n" ], Learning::AdjCards.focus(card, "kaltem Wasser")
    assert_equal [ "kalten Wassers", "mit kaltem Wasser", "strong-gen" ], C.gen_contrast(card)
  end
end
