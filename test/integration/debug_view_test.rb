require "test_helper"

class DebugViewTest < ActionDispatch::IntegrationTest
  test "admins see how a quiz answer was read; other learners do not" do
    user = users(:mara)
    user.update_columns(role: "admin")
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    card = { "format" => "adj", "drill_kind" => "adj", "lemma" => "ex:z:1", "word" => "neu", "sentence" => "Wir stellen uns an ___.",
             "form" => "den neuen Schrank", "ending" => "en", "options" => [ "dem neuen Schrank", "den neue Schrank", "den neuen Schrank", "der neue Schrank" ],
             "full" => "Wir stellen uns an den neuen Schrank.", "case" => "akk", "gn" => "m", "decl" => "weak", "noun" => "Schrank",
             "det" => "den", "det_lemma" => "der", "det_type" => "def", "adj_index" => 1, "trigger" => "prep:an",
             "phrase_cases" => { "den neuen Schrank" => "akk", "den neue Schrank" => "akk", "dem neuen Schrank" => "dat", "der neue Schrank" => "nom" },
             "result" => nil, "answer" => nil }
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card, card.dup ], size: 2,
                                     kind: "mixed", started_at: Time.current)
    get "/quiz/#{drill.public_id}"
    assert_select "section.debug"
    post "/quiz/#{drill.public_id}/antworten", params: { card: 0, answer: "dem neuen Schrank" }
    follow_redirect!
    assert_match "Fall-Fehler", response.body
    assert_match "prep", response.body

    user.update_columns(role: "user")
    get "/quiz/#{drill.public_id}"
    assert_select "section.debug", 0
  end
end
