require "test_helper"

# "Warum dieser Kasus?": the failed item's own trigger sentence and the government card ride along with the feedback.
class Content::WhyCaseTest < ActiveSupport::TestCase
  setup do
    load_seed_subset!(take: 120)
    @helfen = Exercise.find_by!(source_ref: "seed.0074")
    @geben = Exercise.find_by!(source_ref: "seed.0072")
    @mit = Exercise.find_by!(source_ref: "seed.0075")
  end

  test "the card is chosen from the item's own trigger" do
    assert_equal "GOV.VERB.DAT", Content::Exercises.government_card(@helfen).id
    assert_equal "GOV.VERB.DATAKK", Content::Exercises.government_card(@geben).id
    assert_equal "GOV.PREP.DAT", Content::Exercises.government_card(@mit).id
  end

  test "why_case carries the trigger sentence of the exercise and a card reference" do
    why = Content::Exercises.why_case(@helfen, "A1")
    assert_equal({ "kind" => "verb", "id" => "helfen", "text" => "„helfen“ braucht immer den Dativ: Die Person steht im Dativ." }, why["trigger"])
    ref = why["government_card"]
    assert_equal "GOV.VERB.DAT", ref["card_id"]
    assert_equal "/regeln/GOV.VERB.DAT", ref["url"]
    assert ref["summary"].present?
  end

  test "an exercise without trigger text still gets its card, and one without a usable trigger gets nothing" do
    @helfen.update_columns(trigger_text_de: nil)
    why = Content::Exercises.why_case(@helfen)
    assert_nil why["trigger"]
    assert_equal "GOV.VERB.DAT", why["government_card"]["card_id"]
    @helfen.update_columns(trigger_key: nil)
    assert_nil Content::Exercises.why_case(@helfen)["government_card"]
  end

  test "a wrong article after a dative verb is explained by the verb" do
    c = Content::Exercises.check(@helfen, "den Vater")
    assert_equal :pattern, c.note.source
    assert_equal "akk_for_dat_art", c.note.error_pattern
    assert_includes c.note.text, "„helfen“ braucht immer den Dativ: Die Person steht im Dativ."
    assert_includes c.note.text, "Frage: Wem?"
    assert_includes c.note.text, "„dem Vater“".sub("dem Vater", "dem")
  end

  test "a wrong article after a dative preposition is explained by the preposition" do
    c = Content::Exercises.check(@mit, "den Bus")
    assert_equal "akk_for_dat_art", c.note.error_pattern
    assert_includes c.note.text, "„mit“ braucht immer den Dativ."
  end
end
