require "test_helper"

# A preposition gap shows what it is about in the learner's language; the place explanation is built at read time.
class Content::PrepHintTest < ActiveSupport::TestCase
  test "question and noun in the learner's language" do
    assert_equal "Where from? · shop", Content::PrepHint.text({ kind: "ort_woher", noun: "Laden" }, "en")
    assert_equal "D'où ? · magasin", Content::PrepHint.text({ kind: "ort_woher", noun: "Laden" }, "fr")
    assert_equal "Where to?", Content::PrepHint.text({ kind: "ort_wohin", noun: nil }, "en")
    assert_nil Content::PrepHint.text({ kind: "ort_woher", noun: "Laden" }, "no")
    assert_nil Content::PrepHint.text({ kind: "verb_akk", noun: "Bus" }, "en")
  end

  test "the place explanation follows the code, not the stored text" do
    ex = Exercise.new(gap: { "type" => "prep", "kind" => "ort_wohin" }, answers: [ "ins Ausland" ], trigger_text_de: "alt")
    assert_match "in das", ex.trigger_text_de
    assert_equal "alt", Exercise.new(gap: { "type" => "noun" }, answers: [ "x" ], trigger_text_de: "alt").trigger_text_de
  end
end
