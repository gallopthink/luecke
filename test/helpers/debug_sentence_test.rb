require "test_helper"

class DebugSentenceTest < ActionView::TestCase
  include OwnerDebugHelper

  test "the sentence debug view renders tables" do
    debug = { "exercise" => "ex_X", "source" => "mock", "verdict" => "incorrect",
              "causes" => [ { "slot" => 0, "given" => "kalten", "expected" => "kalter", "cause" => "declension" } ],
              "outcomes" => [ { "rc" => "ADJ.DAT.F.STRONG", "correct" => false, "weight" => 1.0 } ],
              "recorded" => [ { "kind" => "adj", "lemma" => "pair:strong-weak:dat:f", "ok" => false, "after" => { "attempts" => 3, "wrong" => 2, "due" => Time.current.iso8601 } } ] }
    html = render(partial: "shared/debug_sentence", locals: { debug: debug })
    assert_includes html, "Adjektiv: Endung nach der falschen Artikelart"
    assert_includes html, "ADJ.DAT.F.STRONG"
    assert_includes html, "pair:strong-weak:dat:f"
  end
end
