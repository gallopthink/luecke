require "test_helper"

# Equally right prepositions are accepted; places the sentence does not decide are not graded one way (owner, 2026-12-19).
class Content::PrepEquivalentsTest < ActiveSupport::TestCase
  test "known pairs with the same phrase after them" do
    assert_equal [ "bei der Arbeit" ], Content::PrepEquivalents.alternatives("ort_wo", "auf der Arbeit")
    assert_equal [ "an Weihnachten", "über Weihnachten" ], Content::PrepEquivalents.alternatives("zeit_punkt", "zu Weihnachten")
    assert_equal [ "auf die Stelle" ], Content::PrepEquivalents.alternatives("verb_akk", "um die Stelle")
    assert_empty Content::PrepEquivalents.alternatives("verb_akk", "auf den Bus")
    assert_empty Content::PrepEquivalents.alternatives("ort_wo", "an der Universität")
  end

  test "places the sentence does not decide" do
    assert Content::PrepEquivalents.ambiguous_place?("ort_wo", "auf dem Tisch")
    refute Content::PrepEquivalents.ambiguous_place?("ort_wo", "im Kino")
    refute Content::PrepEquivalents.ambiguous_place?("verb_akk", "auf den Tisch")
  end

  test "place explanations say what the preposition means" do
    assert_match "an dem", Content::PrepWhy.place("ort_wo", "am Bahnhof")
    assert_match "Akkusativ", Content::PrepWhy.place("ort_wohin", "ins Ausland")
    assert_match "hinein", Content::PrepWhy.place("ort_wohin", "ins Kino")
    assert_match "nach Hause", Content::PrepWhy.place("ort_wo", "zu Hause")
  end
end
