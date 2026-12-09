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
end
