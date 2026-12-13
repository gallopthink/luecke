require "test_helper"

# DO NOT DELETE. The owner asked twice for the declension grid and it was lost both times (2026-12-01, 2026-12-09: "where is my table to check
# all the declension??? you keep on taking it away"). This test fails if the grid disappears from the drill's adjective cards or from the
# sentence feedback.
class DeclensionGridGuardTest < ActionView::TestCase
  include WordDrillHelper
  include UiHelper

  test "every adjective card has its declension grid: the right cell green, every cell of the pick red" do
    grid = drill_adj_table("format" => "adj", "decl" => "strong", "case" => "akk", "gn" => "pl", "result" => false, "answer" => "frischen", "form" => "frische")
    akk = grid["rows"].find { |r| r["label"] == "Akkusativ" }["cells"]
    assert_equal "expected", akk[3]["state"]
    assert_equal "given", akk[0]["state"]
    assert_includes case_table(grid), "case-table"
  end

  test "the views still render the grids" do
    assert_includes File.read(Rails.root.join("app/views/word_drills/show.html.erb")), "drill_adj_table(card)"
    assert_includes File.read(Rails.root.join("app/views/answers/_feedback.html.erb")), "case_table(e[:table])"
  end

  test "the one exception: an ending of another article type gets the article types side by side instead (owner, 2026-12-13)" do
    card = { "format" => "adj", "decl" => "strong", "case" => "nom", "gn" => "pl", "result" => false, "answer" => "kurzen",
             "form" => "kurze", "ending" => "e" }
    user = User.create!(kind: "guest", last_seen_at: Time.current)
    define_singleton_method(:current_user) { user }
    assert_nil drill_decl_contrast_table(card), "no history of this confusion yet: the full grid"
    2.times { Learning::WordTracker.record!(user, "pair:strong-weak:nom:pl", false, kind: "adj") }
    table = drill_decl_contrast_table(card)
    nom = table[:rows].find { |r| r[:label] == "Nominativ" }[:cells]
    assert_equal [ "kurze", "kurzen" ], nom.map { |c| c[:text] }
    assert_equal [ "expected", "given" ], nom.map { |c| c[:state] }
    assert_nil drill_decl_contrast_table(card.merge("answer" => "kurzes")), "any other wrong ending keeps the full grid"
  end
end
