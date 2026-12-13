require "test_helper"

# A phrase card ("den neuen Schrank") shows two grids after the answer: the article's and the adjective's (owner, 2026-12-13).
class PhraseCardTablesTest < ActionDispatch::IntegrationTest
  test "article grid and adjective grid" do
    user = users(:mara)
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    card = { "format" => "adj", "drill_kind" => "adj", "lemma" => "ex:z:1", "word" => "neu", "sentence" => "Wir stellen uns an ___.",
             "form" => "den neuen Schrank", "ending" => "en", "options" => [ "dem neuen Schrank", "den neue Schrank", "den neuen Schrank", "der neue Schrank" ],
             "full" => "Wir stellen uns an den neuen Schrank.", "case" => "akk", "gn" => "m", "decl" => "weak", "noun" => "Schrank",
             "det" => "den", "det_lemma" => "der", "det_type" => "def", "adj_index" => 1,
             "phrase_cases" => { "den neuen Schrank" => "akk", "den neue Schrank" => "akk", "dem neuen Schrank" => "dat", "der neue Schrank" => "nom" },
             "result" => nil, "answer" => nil }
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card, card.dup ], size: 2,
                                     kind: "mixed", started_at: Time.current)
    post "/quiz/#{drill.public_id}/antworten", params: { card: 0, answer: "dem neuen Schrank" }
    follow_redirect!
    assert_select ".rulecard--table", 2
    assert_match "dem", css_select(".rulecard--table").first.text
  end
end
