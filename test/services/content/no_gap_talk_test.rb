require "test_helper"

# Explanations talk about German, never about the exercise: no "Lücke" in any "Warum dieser Kasus?" text or rule text
# (owner, 2026-12-02: "don't talk about Lücke in the UI"). Instructions ("Schreibe … in die Lücke") are not explanations.
class Content::NoGapTalkTest < ActiveSupport::TestCase
  test "no frame or seed trigger text mentions the gap" do
    %w[frames.yaml seed_sentences.yaml].each do |f|
      offenders = File.readlines(Rails.root.join("data/grammar", f)).grep(/text_de:.*Lücke/)
      assert_empty offenders.first(3), "#{f}: #{offenders.size} trigger texts mention the gap"
    end
  end

  # "Hier braucht man den Dativ" says nothing: the reason names the word that asks for the case (owner, 2026-12-01 "jemandem … wtf",
  # 2026-12-06 "schwindelig … this is no explanation"). Seeds are loaded over their frames, so both files are checked.
  test "indefinite-pronoun reasons name the verb, adjective or preposition" do
    generic = /Braucht der Satz|Hier braucht man den|Präposition oder Verb|Hier ist es das Objekt/
    %w[frames.yaml seed_sentences.yaml].each do |f|
      offenders = File.readlines(Rails.root.join("data/grammar", f)).grep(/id: indefinitpronomen, text_de:/).grep(generic)
      assert_empty offenders.first(3), "#{f}: #{offenders.size} generic reasons"
    end
  end

  test "rule cards, word explanations and feedback templates do not mention the gap" do
    files = Dir[Rails.root.join("data/grammar/rulecards*.yaml")] + Dir[Rails.root.join("config/locales/de/{explain,feedback,notes}*.yml")]
    files.each { |f| assert_no_match(/Lücke/, File.read(f), f) }
  end

  test "genitive reason names the noun, no gap, no wessen; measure words are recognised" do
    t = Content::GenitiveReason.text("Hälfte")
    assert_includes t, "„Hälfte“"
    assert_no_match(/Lücke|wessen/i, t)
    assert Content::GenitiveReason.measure?("Tasse")
    assert_equal "Tasse", Content::GenitiveReason.head_before("Ein Tasse")
  end
end
