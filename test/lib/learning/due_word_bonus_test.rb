require "test_helper"

# A sentence with a word the learner is relearning scores higher (owner, 2026-12-13: "no orphan word, reviewed in different contexts").
class DueWordBonusTest < ActiveSupport::TestCase
  test "a due head word or trigger raises the candidate's score" do
    c = Learning::Candidate.build(id: 1, primary_rc: "X", frame_id: "f", head_lemma: "Limit", trigger_key: "verb:helfen")
    base = Learning::ExerciseChooser.soft_score(c, "X", 1, 0.0)
    assert_operator Learning::ExerciseChooser.soft_score(c, "X", 1, 0.0, {}, {}, Set["Limit"]), :>, base
    assert_operator Learning::ExerciseChooser.soft_score(c, "X", 1, 0.0, {}, {}, Set["verb:helfen"]), :>, base
    assert_equal base, Learning::ExerciseChooser.soft_score(c, "X", 1, 0.0, {}, {}, Set["Tisch"])
  end
end
