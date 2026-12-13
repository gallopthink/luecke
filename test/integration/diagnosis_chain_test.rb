require "test_helper"
require "minitest/mock"

# "Mit kalten Milch": the ending fits a wrong gender AND the ending after an article. One quick question per belief, before the
# correction: the gender card, then the look-alike pair; then the correction lists both (owner, 2026-12-13: "a solution for all users").
class DiagnosisChainTest < ActionDispatch::IntegrationTest
  test "gender check, pair check, then the correction" do
    user = users(:mara)
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    noun = Learning::GenderWords.all.find { |w| w.gender == "f" } || skip("no feminine word in the list")
    card = { "format" => "adj", "drill_kind" => "adj", "lemma" => "ex:k:0", "word" => "kalt", "sentence" => "Mit ___ kochen wir am liebsten.",
             "form" => "kalter #{noun.lemma}", "ending" => "er", "options" => [ "kalte #{noun.lemma}", "kaltem #{noun.lemma}", "kalten #{noun.lemma}", "kalter #{noun.lemma}" ],
             "full" => "Mit kalter #{noun.lemma} kochen wir am liebsten.", "case" => "dat", "gn" => "f", "decl" => "strong", "noun" => noun.lemma,
             "trigger" => "prep:mit", "adj_index" => 0, "phrase_cases" => { "kalter #{noun.lemma}" => "dat" }, "result" => nil, "answer" => nil }
    opts = %w[kalte kaltem kalten kalter]
    pair = { "format" => "pair", "drill_kind" => "adj", "lemma" => "pair:strong-weak:dat:f", "word" => "kalt", "case" => "dat", "gn" => "f",
             "lines" => [ { "sentence" => "Mit ___ Milch kochen wir.", "form" => "kalter", "ending" => "er", "det" => nil, "decl" => "strong", "options" => opts, "full" => "Mit kalter Milch kochen wir." },
                          { "sentence" => "Mit der ___ Milch kochen wir.", "form" => "kalten", "ending" => "en", "det" => "der", "decl" => "weak", "options" => opts, "full" => "Mit der kalten Milch kochen wir." } ],
             "result" => nil, "answer" => nil, "new" => false }
    other = Learning::PronounCards.card_for("helfen", rng: Random.new(1)).merge("drill_kind" => "verb")
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card, other ], size: 2,
                                     kind: "mixed", started_at: Time.current)
    Learning::ContrastCards.stub(:card_for, pair) do
      post "/quiz/#{drill.public_id}/antworten", params: { card: 0, answer: "kalten #{noun.lemma}" }
    end
    assert_redirected_to "/quiz/#{drill.public_id}"
    cards = drill.reload.cards
    assert_equal %w[gender pair], cards[1..2].map { |c| c["format"] }
    assert_equal 1, WordStat.find_by(user: user, kind: "adj", lemma: "habit:en").wrong

    post "/quiz/#{drill.public_id}/antworten", params: { card: 1, answer: "die" }
    assert_redirected_to "/quiz/#{drill.public_id}", "the next question, not the correction yet"
    post "/quiz/#{drill.public_id}/antworten", params: { card: 2, answer: { "0" => "kalter", "1" => "kalten" } }
    assert_redirected_to "/quiz/#{drill.public_id}?answered=0"
    follow_redirect!
    assert_match "Mit der kalten Milch kochen wir.", response.body
  end
end
