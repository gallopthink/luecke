require "test_helper"

# A right answer that is also right in another case proves nothing about the trigger ("gegenüber der Kollegin": Dativ = Genitiv).
class CaseEvidenceTest < Minitest::Test
  def inflector = Grammar::Registry.current.inflector

  def np(kase, noun, number: "sg") = { "type" => "np", "case" => kase, "number" => number, "det" => { "type" => "def" }, "adj" => [], "noun" => noun }

  def test_feminine_dative_is_also_the_genitive
    assert Content::CaseEvidence.ambiguous?(np("dat", "Kollegin"), inflector)
  end

  def test_masculine_dative_differs_from_every_other_object_case
    refute Content::CaseEvidence.ambiguous?(np("dat", "Bahnhof"), inflector)
  end

  def test_the_nominative_is_never_mistaken_for_an_object
    refute Content::CaseEvidence.ambiguous?(np("nom", "Kollegin"), inflector)
  end

  def test_feminine_accusative_is_not_ambiguous_with_the_dative
    refute Content::CaseEvidence.ambiguous?(np("akk", "Kollegin"), inflector)
  end
end
