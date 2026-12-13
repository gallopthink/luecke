require "test_helper"

# A word whose translation the learner opens becomes vocabulary, practised in the quiz (owner, 2026-12-13).
class LookupVocabTest < ActionDispatch::IntegrationTest
  test "a look-up is recorded once per half hour, and comes back as a translation card" do
    user = users(:mara)
    user.update!(translation_language: "en")
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    post "/nachschlagen", params: { lemma: "notieren", word: "notiert" }, as: :json
    post "/nachschlagen", params: { lemma: "notieren", word: "notiert" }, as: :json
    stat = WordStat.find_by(user: user, kind: "vocab", lemma: "notieren")
    assert_equal 1, stat.wrong
    post "/nachschlagen", params: { lemma: "keinwortxyz" }, as: :json
    assert_nil WordStat.find_by(user: user, kind: "vocab", lemma: "keinwortxyz")

    card = Learning::VocabCards.card_for("notieren", "en", rng: Random.new(1))
    assert_equal "to note down", card["form"]
    assert_equal 4, card["options"].size
    assert card["options"].all? { |o| o.start_with?("to ") }, "verbs among verbs: #{card["options"]}"
  end

  test "verb forms find their infinitive" do
    assert_equal "notieren", Content::Glossary.resolve("notiert", "en").first
    assert_equal "arbeiten", Content::Glossary.resolve("gearbeitet", "en").first
  end
end
