require "test_helper"

# "Warum dieser Kasus?" is left out when the answer itself proves the case was right (only the plural or the gender slipped).
class Content::CaseWasRightTest < ActiveSupport::TestCase
  include WordExplainerSupport

  def right?(gap, typed)
    r = explain_wrong(gap, typed, trigger: "prep:mit")
    Content::Exercises.case_was_right?(r[:diagnosis], r[:exercise])
  end

  test "mit schwarzen Haare: the adjective is Dativ, only the plural -n is missing -> no case reason" do
    assert right?(np("dat", "pl", "none", [ "schwarz" ], "Haar"), "schwarzen Haare")
  end

  test "a wrong case ending keeps the case reason" do
    refute right?(np("dat", "pl", "none", [ "schwarz" ], "Haar"), "schwarze Haaren")
    refute right?(np("dat", "sg", "def", [], "Vater"), "den Vater")
  end

  test "a plural slip with nothing else that shows the case keeps the case reason" do
    refute right?(np("dat", "pl", "none", [], "Haar"), "Haare")
  end
end

# "…, um [den Bus] zu kriegen": the infinitive's verb decides the case, not the preposition "um".
class Content::UmZuTest < ActiveSupport::TestCase
  test "the verb of an um-zu infinitive is found, the preposition um is left alone" do
    assert_equal "kaufen", Content::Rechip.um_zu_verb("Er ist reich genug, um", "zu kaufen.")
    assert_equal "aufschreiben", Content::Rechip.um_zu_verb("Bitte benutze einen Bleistift, um", "aufzuschreiben.")
    assert_equal "erhalten", Content::Rechip.um_zu_verb("Ich habe alles versucht, um", "am Leben zu erhalten.")
    assert_nil Content::Rechip.um_zu_verb("Ich bin sehr glücklich, mich um", "kümmern zu dürfen.")
    assert_nil Content::Rechip.um_zu_verb("Es dreht sich nicht um", ", sondern um ihren Charakter.")
  end
end
