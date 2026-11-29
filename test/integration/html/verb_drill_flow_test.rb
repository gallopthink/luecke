require "test_helper"

# The werden drill through the real HTML channel: the page renders without case/number labels, a wrong form gets
# "Warum diese Form?" and a per-word explanation, a right form is accepted.
class VerbDrillFlowTest < ActionDispatch::IntegrationTest
  setup do
    load_playable_pool!
    Content::SeedLoader.load!
  end

  def put_verb_exercise_first(source_ref)
    round_id = start_round_html
    item_id, = form_fields
    item = SessionItem.find_by!(public_id: item_id)
    verb = Exercise.find_by!(source: "seed", source_ref: source_ref)
    item.update_columns(exercise_id: verb.id, chip_order: verb.chips)
    get "/runden/#{round_id}/uebung"
    [ round_id, verb ]
  end

  test "the page shows the sentence with the infinitive chip and no case or number label" do
    _round, verb = put_verb_exercise_first("werden.013")
    assert_response :success
    assert_select "ul.chips li", text: "werden"
    assert_select "span.gap[role=img]", 1
    refute_includes response.body, "Singular"
    refute_includes response.body, verb.answers.first
  end

  test "a wrong form is explained with the reason for the form; the right form is accepted" do
    round_id, = put_verb_exercise_first("werden.037") # Wenn ich mehr Zeit hätte, ___ ich ... -> würde
    answer_html(round_id, "wurde")
    assert_response :success
    assert_includes response.body, "Warum diese Form?"
    assert_includes response.body, "Konjunktiv II"
    assert_includes response.body, "würde"
    refute_includes response.body, "Warum dieser Kasus?"
  end

  test "typing the right form is correct" do
    round_id, = put_verb_exercise_first("werden.049")
    answer_html(round_id, "worden")
    assert_response :success
    assert_includes response.body, "Richtig"
  end
end
