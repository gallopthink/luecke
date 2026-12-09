require "test_helper"

# Adjective-ending cards from the learner's missed sentences, and plural cards for nouns of imported sentences.
class Learning::AdjCardsTest < ActionDispatch::IntegrationTest
  include PlayHelpers

  setup { load_playable_pool!(take: 200) }

  test "an adjective card leaves only the adjective open and offers four endings, the right one among them" do
    card = Exercise.all.lazy.filter_map { |e| (slot = Learning::AdjCards.adj_slot(e)) && Learning::AdjCards.card_for(Learning::AdjCards.key(e, slot)) }.first
    refute_nil card, "an adjective card can be built from the sample"
    assert_equal 1, card["sentence"].scan("___").size
    assert_equal 4, card["options"].uniq.size
    assert_includes card["options"], card["form"]
    assert_equal card["sentence"].sub("___", card["form"]), card["full"]
    assert_equal [ true, { card["lemma"] => true } ], Learning::WordDrillPlay.grade(card, card["form"])
  end

  test "a missed adjective ending in a sentence becomes a drill word of kind adj" do
    start_round_html
    user = User.order(:id).last
    ex = Exercise.all.find { |e| Learning::AdjCards.adj_slot(e) }
    skip "no exercise with an adjective in the sample" unless ex
    key = Learning::AdjCards.key(ex, Learning::AdjCards.adj_slot(ex))
    Learning::WordTracker.record!(user, key, false, kind: "adj")
    assert Learning::WordDrillPlay.needed?(WordStat.find_by(user_id: user.id, kind: "adj", lemma: key), Time.current)
    assert_includes Learning::WordDrillTrigger.due_kinds(user).map(&:first), "adj"
  end

  test "the adjective card page asks with four buttons and shows the full sentence after a wrong pick" do
    start_round_html
    user = User.order(:id).last
    card = Exercise.all.lazy.filter_map { |e| (slot = Learning::AdjCards.adj_slot(e)) && Learning::AdjCards.card_for(Learning::AdjCards.key(e, slot)) }.first
    card = card.merge("drill_kind" => "adj")
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card, card ], size: 2, kind: "mixed", started_at: Time.current)
    get "/woerter/#{drill.public_id}"
    assert_response :success
    assert_select ".drill__choices--grid button[name=answer]", 4
    wrong = (card["options"] - [ card["form"] ]).first
    post "/woerter/#{drill.public_id}/antworten", params: { card: 0, answer: wrong }
    follow_redirect! if response.redirect?
    assert_select "b", text: card["full"]
    assert_select ".casebar__c--ok", text: /#{card["form"]}/
    assert_select ".casebar__c--bad", text: /#{wrong}/
  end

  test "an ending that is right for another gender is a gender slip of the noun (gutes Musik)" do
    card = { "noun" => "Musik", "form" => "gute", "ending" => "e", "options" => %w[gute guten guter gutes], "case" => "akk", "gn" => "f", "decl" => "strong" }
    assert_equal "Musik", Learning::AdjCards.gender_slip(card, "gutes")
    assert_nil Learning::AdjCards.gender_slip(card, "gute")
    weak = card.merge("decl" => "weak", "form" => "gute", "options" => %w[gute guten guter gutes])
    assert_nil Learning::AdjCards.gender_slip(weak, "guter"), "-er is no weak Akkusativ ending of any gender"
  end

  test "an ending right for another case is a case slip of the verb that asks for the case (starker Kaffee after trinken)" do
    card = { "noun" => "Kaffee", "form" => "starken", "ending" => "en", "options" => %w[starke starken starker starkes], "case" => "akk",
             "gn" => "m", "decl" => "strong", "trigger" => "verb:trinken" }
    assert_equal %w[verb trinken], Learning::AdjCards.case_slip(card, "starker")
    assert_nil Learning::AdjCards.gender_slip(card, "starker"), "-er is no strong Akkusativ ending of another gender"
    assert_nil Learning::AdjCards.case_slip(card.merge("trigger" => nil), "starker")
  end

  test "a plural noun never gets a gender slip (zwei neuen Mitarbeiter)" do
    card = { "noun" => "Mitarbeiter", "form" => "neue", "ending" => "e", "options" => %w[neue neuen neuer neues], "case" => "akk", "gn" => "pl",
             "decl" => "strong", "trigger" => "verb:suchen" }
    assert_nil Learning::AdjCards.gender_slip(card, "neuen")
    assert_equal %w[verb suchen], Learning::AdjCards.case_slip(card, "neuen")
  end
end
