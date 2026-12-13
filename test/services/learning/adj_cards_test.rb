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
    get "/quiz/#{drill.public_id}"
    assert_response :success
    assert_select ".drill__choices--grid button[name=answer]", 4
    wrong = (card["options"] - [ card["form"] ]).first
    post "/quiz/#{drill.public_id}/antworten", params: { card: 0, answer: wrong }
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
    # -en is the ending after "die" (die neuen Mitarbeiter): a declension slip, not a case one (owner, 2026-12-13)
    assert_nil Learning::AdjCards.case_slip(card, "neuen")
    assert_equal %w[verb suchen], Learning::AdjCards.case_slip(card, "neuer")
  end

  test "einige frischen Produkte is a declension slip: neither case nor gender" do
    card = { "noun" => "Produkt", "form" => "frische", "ending" => "e", "case" => "akk", "gn" => "pl", "decl" => "strong", "trigger" => "verb:verkaufen" }
    assert_nil Learning::AdjCards.case_slip(card, "frischen")
    assert_nil Learning::AdjCards.gender_slip(card, "frischen")
  end

  test "the article and the noun go into the gap: one phrase per case, plus the right article with a wrong ending" do
    tokens = [ { "role" => "det", "lemma" => "der", "form" => "den", "facets" => [ { "det_type" => "def", "case" => "akk", "gn" => "m" } ] },
               { "role" => "adj", "lemma" => "neu", "form" => "neuen" }, { "role" => "noun", "lemma" => "Tisch", "form" => "Tisch" } ]
    ph = Learning::AdjCards.np_phrases(tokens, 1, "neu", { "decl" => "weak", "case" => "akk", "gn" => "m" })
    assert_equal [ 0, 2 ], [ ph[:from], ph[:to] ]
    assert_equal "den neuen Tisch", ph[:right]
    assert_includes ph[:options], "dem neuen Tisch"
    assert ph[:options].any? { |o| o.start_with?("den ") && o != "den neuen Tisch" }, "a wrong ending after the right article: #{ph[:options]}"
    assert_equal "dat", ph[:cases]["dem neuen Tisch"]
    card = { "form" => ph[:right], "ending" => "en", "case" => "akk", "gn" => "m", "decl" => "weak", "trigger" => "prep:an", "noun" => "Tisch",
             "adj_index" => 1, "phrase_cases" => ph[:cases] }
    assert_equal %w[prep an], Learning::AdjCards.case_slip(card, "dem neuen Tisch")
    assert_nil Learning::AdjCards.gender_slip(card, "dem neuen Tisch")
  end

  test "a noun with a case ending goes into the gap even without an article (hohen Stresses)" do
    tokens = [ { "role" => "adj", "lemma" => "hoch", "form" => "hohen" }, { "role" => "noun", "lemma" => "Stress", "form" => "Stresses" } ]
    ph = Learning::AdjCards.np_phrases(tokens, 0, "hoh", { "decl" => "strong", "case" => "gen", "gn" => "m" })
    skip "Stress not in the lexicon" unless ph
    assert_equal "hohen Stresses", ph[:right]
    assert_includes ph[:options], "hohem Stress", "the rival case (Dativ) with its own noun form"
    # a 2 x 2 square: each adjective form and each noun form twice, so neither gives the answer away (owner, 2026-12-13)
    assert_equal [ 2 ], ph[:options].map { |o| o.split.first }.tally.values.uniq
    assert_equal [ 2 ], ph[:options].map { |o| o.split.last }.tally.values.uniq
  end

  test "the focus of a miss is exactly what went wrong" do
    q = { "lemma" => "ex:a:1", "noun" => "Freund", "form" => "alte", "ending" => "e", "case" => "akk", "gn" => "pl", "decl" => "strong",
          "sentence" => "Auf der Party treffe ich viele ___ Freunde." }
    assert_equal [ "adj", "pair:strong-weak:akk:pl" ], Learning::AdjCards.focus(q, "alten"), "viele alten: the ending after die read into viele -> the pair die alten / viele alte"
    assert_equal [ "adj", "ex:a:1" ], Learning::AdjCards.focus(q, "altes"), "another wrong ending: the ending itself"
    m = { "lemma" => "ex:b:1", "noun" => "Musik", "form" => "gute", "ending" => "e", "case" => "akk", "gn" => "f", "decl" => "strong", "trigger" => "verb:hören" }
    assert_equal [ "gender", "Musik" ], Learning::AdjCards.focus(m, "gutes")
    k = { "lemma" => "ex:c:1", "noun" => "Kaffee", "form" => "starken", "ending" => "en", "case" => "akk", "gn" => "m", "decl" => "strong", "trigger" => "verb:trinken" }
    assert_equal %w[verb trinken], Learning::AdjCards.focus(k, "starker")
  end

  test "meinen gute Freund: right article, so the case and the gender were known; the miss is the adjective's ending" do
    card = { "lemma" => "ex:d:2", "noun" => "Freund", "form" => "meinen guten Freund", "ending" => "en", "case" => "akk", "gn" => "m",
             "decl" => "mixed", "trigger" => "prep:neben", "det" => "meinen", "adj_index" => 1,
             "phrase_cases" => { "meinen guten Freund" => "akk", "meinen gute Freund" => "akk", "meinem guten Freund" => "dat", "mein guter Freund" => "nom" } }
    assert_nil Learning::AdjCards.case_slip(card, "meinen gute Freund")
    assert_nil Learning::AdjCards.gender_slip(card, "meinen gute Freund")
    assert_equal [ "adj", "ex:d:2" ], Learning::AdjCards.focus(card, "meinen gute Freund")
    assert_equal %w[prep neben], Learning::AdjCards.focus(card, "meinem guten Freund")
  end

  test "no choice can be ruled out by its look: endings of another gender compete (komplett__ Chaos)" do
    tokens = [ { "role" => "adj", "lemma" => "komplett", "form" => "komplettes" } ]
    assert_nil Learning::AdjCards.np_phrases(tokens, 0, "komplett", { "decl" => "strong", "case" => "nom", "gn" => "n" })
    rivals = Learning::AdjCards.competing_endings("strong", "nom", "n", "es").first(3)
    assert_includes rivals, "er", "-er (masculine) must be offered next to -es (neuter)"
    assert_includes rivals, "e"
  end

  test "every other card asks the gender: the article of another gender in the same case (diesen vollen Bahn)" do
    hit = %w[Bahn Straße Tasche Zeitung Stadt Firma Woche].find do |n|
      toks = [ { "role" => "det", "lemma" => "dieser", "form" => "diese", "facets" => [ { "det_type" => "dem", "case" => "akk", "gn" => "f" } ] },
               { "role" => "adj", "lemma" => "voll", "form" => "volle" }, { "role" => "noun", "lemma" => n, "form" => n } ]
      ph = Learning::AdjCards.np_phrases(toks, 1, "voll", { "decl" => "weak", "case" => "akk", "gn" => "f" })
      ph && ph[:genders].any?
    end
    assert hit, "some feminine nouns get a masculine or neuter article among the choices"
  end

  test "a singular card with an article hides both case and gender: three articles x two endings (der / die / dem kaputte Steckdose)" do
    toks = [ { "role" => "det", "lemma" => "der", "form" => "der", "facets" => [ { "det_type" => "def", "case" => "dat", "gn" => "f" } ] },
             { "role" => "adj", "lemma" => "kaputt", "form" => "kaputten" }, { "role" => "noun", "lemma" => "Steckdose", "form" => "Steckdose" } ]
    ph = Learning::AdjCards.np_phrases(toks, 1, "kaputt", { "decl" => "weak", "case" => "dat", "gn" => "f" })
    assert_equal 6, ph[:options].size
    assert_equal %w[dem der die], ph[:options].map { |o| o.split.first }.uniq.sort
    assert ph[:options].map { |o| o.split.first }.tally.values.all?(2), "each article twice"
  end
end
