require "test_helper"

class UiHelperTest < ActionView::TestCase
  include UiHelper

  test "pct_class rounds to tenths and clamps" do
    assert_equal "pct-30", pct_class(3, 10)
    assert_equal "pct-0", pct_class(0, 0)
    assert_equal "pct-100", pct_class(12, 10)
  end

  test "eszett_words lists every token typed with ss (D-10)" do
    assert_equal "großen, Straßen", eszett_words({ typed: "grossen", expected: "großen", more: [ { typed: "Strassen", expected: "Straßen" } ] })
    assert_equal "Straße", eszett_words({ "typed" => "Strasse", "expected" => "Straße" })
    assert_equal "", eszett_words(nil)
  end

  test "sentence_html puts the gap in and keeps closing punctuation attached" do
    html = sentence_html({ sentence_before: "Ich gebe", sentence_after: "ein Buch." })
    assert_includes html, 'class="gap"'
    html = sentence_html({ sentence_before: "Das ist", sentence_after: "." }, fill: "meine Freundin", fill_state: :ok)
    assert_match(%r{</span>\.\z}, html)
    assert_includes html, "gap--ok"
  end

  test "the gap names its number right under itself and a plural gap gets its own colour class" do
    pl = sentence_html({ sentence_before: "Ich helfe", sentence_after: ".", number_label: "pl" })
    assert_match(/class="gap gap--pl"/, pl)
    assert_match(%r{<span class="gap__tag gap__tag--pl">Plural</span>}, pl)
    sg = sentence_html({ sentence_before: "Ich helfe", sentence_after: ".", number_label: "sg" })
    assert_no_match(/gap--pl/, sg)
    assert_match(/>Singular</, sg)
    assert_no_match(/gap__tag/, sentence_html({ sentence_before: "Ich helfe", sentence_after: "." }))
    formal = sentence_html({ sentence_before: "Im Saal hört die Kollegin", sentence_after: "sehr gut.", register_label: "formal" })
    assert_match(%r{<span class="gap__tag gap__tag--formal">formell</span>}, formal)
    assert_match(/class="gap gap--formal"/, formal)
    assert_no_match(/gap--pl/, formal)
  end

  test "sentence_html escapes the typed answer" do
    assert_no_match(/<script/, sentence_html({ sentence_before: "a", sentence_after: "b" }, fill: "<script>x</script>"))
  end

  test "diff_token underlines the differing ending and adds screen reader text" do
    token = { given: "kleinen", expected: "kleine", status: "wrong", ending_diff: { common: "klein", given_tail: "en", expected_tail: "e" } }
    given = diff_token(token, :given)
    assert_includes given, "klein<u>en</u>"
    assert_includes given, 'class="vh"'
    assert_includes diff_token(token, :expected), "klein<u>e</u>"
    assert_nil diff_token({ given: nil, expected: "x", status: "missing" }, :given)
  end

  test "meter shows filled cells" do
    assert_equal 3, meter(3, "mid").scan('class="on"').size
  end

  test "tab_items hides Stärken when the feature flag is off" do
    assert_includes tab_items.map { |i| i[:key] }, :strengths
    features = Rails.configuration.x.features
    Rails.configuration.x.features = ActiveSupport::OrderedOptions.new.tap { |o| o.strengths = false }
    refute_includes tab_items.map { |i| i[:key] }, :strengths
  ensure
    Rails.configuration.x.features = features
  end
end
