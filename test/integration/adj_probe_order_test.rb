require "test_helper"

# The gender check after an ambiguous adjective slip is asked BEFORE that card's correction (owner, 2026-12-13: "you put the test after
# the correction, this is wrong, it needs to be before"); its answer leads to the correction.
class AdjProbeOrderTest < ActionDispatch::IntegrationTest
  test "wrong adjective -> gender card (no correction yet) -> the adjective's correction" do
    user = users(:mara)
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    adj = { "format" => "adj", "drill_kind" => "adj", "lemma" => "ex:x:1", "word" => "neu", "sentence" => "Wir demonstrieren gegen ein ___ Gesetz.",
            "form" => "neues", "ending" => "es", "options" => %w[neue neuen neuer neues], "full" => "Wir demonstrieren gegen ein neues Gesetz.",
            "case" => "akk", "gn" => "n", "decl" => "mixed", "noun" => "Gesetz", "trigger" => "prep:gegen", "result" => nil, "answer" => nil }
    other = Learning::PronounCards.card_for("helfen", rng: Random.new(1)).merge("drill_kind" => "verb")
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ adj, other ], size: 2,
                                     kind: "mixed", started_at: Time.current)

    post "/quiz/#{drill.public_id}/antworten", params: { card: 0, answer: "neuen" }
    assert_redirected_to "/quiz/#{drill.public_id}"
    follow_redirect!
    assert_select "b", text: adj["full"], count: 0
    assert_select "button[name=answer][value=das]"

    post "/quiz/#{drill.public_id}/antworten", params: { card: 1, answer: "das" }
    # the second quick question (the preposition: gegen + ?) comes before the correction too
    assert_redirected_to "/quiz/#{drill.public_id}"
    prep = drill.reload.cards[2]
    post "/quiz/#{drill.public_id}/antworten", params: { card: 2, answer: prep["form"] }
    assert_redirected_to "/quiz/#{drill.public_id}?answered=0"
    follow_redirect!
    assert_select "b", text: adj["full"]
  end
end
