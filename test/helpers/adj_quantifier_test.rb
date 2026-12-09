require "test_helper"

class AdjQuantifierTest < ActionView::TestCase
  include WordDrillHelper

  test "names einige instead of saying no article" do
    card = { "decl" => "strong", "case" => "akk", "gn" => "pl", "ending" => "e", "form" => "frische",
             "sentence" => "Der Händler verkauft einige ___ Produkte.", "full" => "Der Händler verkauft einige frische Produkte." }
    assert_includes adj_fact(card), "nach „einige“"
    assert_includes adj_rule(card), "einige frische Produkte"
  end

  test "bare noun keeps the no-article explanation" do
    card = { "decl" => "strong", "case" => "akk", "gn" => "m", "ending" => "en", "form" => "starken", "sentence" => "Wir trinken ___ Kaffee." }
    assert_nil adj_quantifier(card)
  end
end
