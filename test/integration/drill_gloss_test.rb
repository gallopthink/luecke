require "test_helper"

# The quiz shows the same word popovers as the sentence rounds (owner, 2026-12-13: "the translation on the quiz seems broken").
class DrillGlossTest < ActionDispatch::IntegrationTest
  test "quiz sentences carry the word translations of the learner's language" do
    user = users(:mara)
    user.update!(translation_language: "en")
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    card = Learning::PrepCards.card_for("mit", rng: Random.new(1)).merge("drill_kind" => "prep")
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card, card.dup ], size: 2,
                                     kind: "mixed", started_at: Time.current)
    get "/quiz/#{drill.public_id}"
    assert_response :success
    assert_select ".drill__word .gl[data-gloss]"
  end
end
