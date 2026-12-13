require "test_helper"

class VerbFinalCardTest < ActionDispatch::IntegrationTest
  test "the verb-final card asks for the clause, shows the clock when timed, and names the slip" do
    user = users(:mara)
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    card = Learning::VerbFinal.card(Learning::VerbFinal.item("w1"), {}).merge("seconds" => 9)
    gender = Learning::GenderWords.all.first.to_card.merge("drill_kind" => "gender", "seconds" => 3, "stress" => true, "result" => nil, "answer" => nil, "new" => false)
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card, gender ], size: 2,
                                     kind: "mixed", started_at: Time.current)
    get "/quiz/#{drill.public_id}"
    assert_response :success
    assert_select "input[name=answer][type=text]"
    assert_select "[data-controller=answer-timer][data-answer-timer-seconds-value='9']"

    post "/quiz/#{drill.public_id}/antworten", params: { card: 0, answer: "die Nacht war kurz" }
    follow_redirect!
    assert_select "b", text: "Ich bin müde, weil die Nacht kurz war."
    assert_match "Das Verb gehört ans Ende", response.body

    get "/quiz/#{drill.public_id}"
    assert_select "[data-controller=answer-timer][data-answer-timer-seconds-value='3']"
    post "/quiz/#{drill.public_id}/antworten", params: { card: 1, answer: "", timeout: "1" }
    follow_redirect!
    assert_match "Zu langsam", response.body
  end
end
