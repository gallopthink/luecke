require "test_helper"

# The pronoun card of the word drill: "Ich helfe ___ gern. (du)" with dir / dich, then the sentence and the two forms as a bar.
class PronounDrillCardTest < ActionDispatch::IntegrationTest
  include PlayHelpers

  setup { load_playable_pool!(take: 40) }

  test "a pronoun card is asked and, after a wrong pick, shows the full sentence and the right form green" do
    start_round_html
    user = User.order(:id).last
    card = Learning::PronounCards.card_for("helfen", rng: Random.new(2)).merge("drill_kind" => "verb")
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card, card.merge("lemma" => "helfen") ],
                                     size: 2, kind: "mixed", started_at: Time.current)
    get "/woerter/#{drill.public_id}"
    assert_response :success
    assert_select ".drill__word", text: /Ich helfe ___ gern\./
    assert_select "button[name=answer]", 2
    wrong = (card["options"] - [ card["form"] ]).first
    post "/woerter/#{drill.public_id}/antworten", params: { card: 0, answer: wrong }
    follow_redirect! if response.redirect?
    assert_response :success
    assert_select "b", text: card["full"]
    assert_select ".casebar__c--ok", text: /#{card["form"]}/
    assert_select ".casebar__c--bad", text: /#{wrong}/
  end
end
