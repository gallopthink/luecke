require "test_helper"

# A quick gender question after the round's LAST answer: back from it, the learner sees that answer's correction before the recap
# (owner, 2026-12-18: "the correction of the original exercise never came through").
class ProbeCorrectionTest < ActionDispatch::IntegrationTest
  include PlayHelpers
  setup { load_playable_pool! }

  test "after the 10th answer and its gender question, the correction comes first, then Weiter leads to the recap" do
    round_id = start_round_html
    9.times do
      item_id, = form_fields
      answer_html(round_id, expected_answer(current_exercise_id(item_id)))
      post "/runden/#{round_id}/weiter"
      follow_redirect!
    end
    item_id, = form_fields
    user = SessionItem.find_by!(public_id: item_id).learning_session.user
    probe = Learning::GenderProbe.create!(user, "Chef") # as if the last answer could not tell gender from ending
    answer_html(round_id, wrong_same_length(current_exercise_id(item_id)))
    assert_redirected_to "/quiz/#{probe.public_id}"
    follow_redirect!
    post "/quiz/#{probe.public_id}/antworten", params: { card: 0, answer: probe.cards.first["article"] }
    follow_redirect! while response.redirect?
    # the probe's own feedback, then its "Weiter" (recap of a probe goes back to the round)
    get "/quiz/#{probe.public_id}/auswertung"
    follow_redirect! while response.redirect? && !request.path.end_with?("/uebung")
    assert_match %r{/runden/#{round_id}/uebung}, response.location || request.fullpath
    follow_redirect! if response.redirect?
    assert_response :success
    assert_select "#sentence .gap--bad, #sentence .gap--filled", minimum: 1 # the correction of the last sentence
    post "/runden/#{round_id}/weiter"
    assert_redirected_to "/runden/#{round_id}/auswertung"
  end
end
