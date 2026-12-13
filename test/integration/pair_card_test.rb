require "test_helper"

class PairCardTest < ActionDispatch::IntegrationTest
  test "the pair card asks both sentences and grades both picks" do
    user = users(:mara)
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    opts = %w[müde müden müder müdes]
    card = { "format" => "pair", "drill_kind" => "adj", "lemma" => "pair:mixed-weak:nom:m", "word" => "müde", "case" => "nom", "gn" => "m",
             "lines" => [ { "sentence" => "Da sitzt ein ___ Mann.", "form" => "müder", "ending" => "er", "det" => "ein", "decl" => "mixed", "options" => opts, "full" => "Da sitzt ein müder Mann." },
                          { "sentence" => "Da sitzt der ___ Mann.", "form" => "müde", "ending" => "e", "det" => "der", "decl" => "weak", "options" => opts, "full" => "Da sitzt der müde Mann." } ],
             "result" => nil, "answer" => nil, "new" => false }
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card, card.dup ], size: 2,
                                     kind: "mixed", started_at: Time.current)
    get "/quiz/#{drill.public_id}"
    assert_select "input[type=radio][name='answer[0]']", 4
    assert_select "input[type=radio][name='answer[1]']", 4
    post "/quiz/#{drill.public_id}/antworten", params: { card: 0, answer: { "0" => "müder", "1" => "müder" } }
    follow_redirect!
    assert_select ".pair__row--bad .pair__cue", "der"
    assert_select ".pair__row--bad s", "müder"
    assert_select ".pair__row--ok .pair__ending", "er"
    assert_match "keine Endung", response.body
    assert_equal false, drill.reload.cards[0]["result"]
    assert_equal 1, WordStat.find_by(user: user, kind: "adj", lemma: "pair:mixed-weak:nom:m").wrong
  end
end
