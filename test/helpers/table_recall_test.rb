require "test_helper"

# The grids of a quiz card say what was asked, picked and right on top: the sentence and the choices are scrolled away by then, and with
# two grids "einem ✗" in two columns is easy to misread (owner, 2026-12-13).
class TableRecallTest < ActionView::TestCase
  include UiHelper
  include WordDrillHelper

  test "a missed phrase card's grid names the case, the pick and the right phrase" do
    card = { "format" => "adj", "case" => "dat", "gn" => "f", "result" => false, "answer" => "einem schweren Tür", "form" => "einer schweren Tür" }
    html = case_table({ caption: "Unbestimmter Artikel", headers: %w[m], rows: [ { label: "Dativ", cells: [ { text: "einer", state: "expected" } ] } ],
                        recall: drill_table_recall(card) })
    assert_includes html, "Gesucht:"
    assert_includes html, "Dativ · feminin"
    assert_includes html, "einem schweren Tür"
    assert_includes html, "einer schweren Tür"
  end
end
