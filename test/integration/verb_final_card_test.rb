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
    assert_select "[data-controller=answer-timer][data-answer-timer-seconds-value='9'][data-answer-timer-cards-value='4']"
    # the words as cards, besides the typing box (owner, 2026-12-13)
    assert_equal %w[die kurz Nacht war waren], css_select(".vtile[data-word]").map { |b| b["data-word"] }.sort_by(&:downcase)

    post "/quiz/#{drill.public_id}/antworten", params: { card: 0, answer: "die Nacht war kurz" }
    follow_redirect!
    assert_select "b", text: "Ich bin müde, weil die Nacht kurz war."
    assert_match "Das Verb gehört ans Ende", response.body

    get "/quiz/#{drill.public_id}"
    assert_select "[data-controller=answer-timer][data-answer-timer-seconds-value='3']"
    post "/quiz/#{drill.public_id}/antworten", params: { card: 1, answer: "", timeout: "1" }
    follow_redirect!
    assert_match "Zu langsam", response.body

    # the recap shows the points won (a wrong card and a late one: none)
    drill.reload.update!(status: "completed", completed_at: Time.current)
    get "/quiz/#{drill.public_id}/auswertung"
    assert_response :success
    assert_select ".rbar[aria-label=Punkte] [data-to='0']"
  end

  test "a right level-3 clause under the clock is saved with its 4 points (band stays 1..3)" do
    user = users(:mara)
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    item = Learning::VerbFinal.items.find { |i| i["level"] == 3 }
    card = Learning::VerbFinal.card(item, {}).merge("seconds" => 30)
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card ], size: 1, kind: "mixed", started_at: Time.current)
    post "/quiz/#{drill.public_id}/antworten", params: { card: 0, answer: item["answer"] }
    assert_response :see_other
    assert_equal 4, PointsEvent.where(word_drill: drill).sum(:points)
  end
end
