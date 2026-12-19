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
    post "/nachschlagen", params: { lemma: "keinwortxyz" }, as: :json # lower case, no translation: not a noun, ignored
    assert_nil WordStat.find_by(user: user, kind: "vocab", lemma: "keinwortxyz")
    post "/nachschlagen", params: { lemma: "dem", word: "dem" }, as: :json # grammar word: translated, never a vocabulary card
    assert_nil WordStat.find_by(user: user, kind: "vocab", lemma: "dem")

    card = Learning::VocabCards.card_for("notieren", "en", rng: Random.new(1))
    assert_equal "to note down", card["form"]
    assert_equal 4, card["options"].size
    assert card["options"].all? { |o| o.start_with?("to ") }, "verbs among verbs: #{card["options"]}"
  end

  test "a noun without a translation: clickable, noted for translation, and already a word to learn (owner, 2026-12-19)" do
    user = users(:mara)
    user.update!(translation_language: "en")
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    file = Content::Glossary.pending_file
    FileUtils.rm_f(file)
    post "/nachschlagen", params: { lemma: "Wegweiserxyz", word: "Wegweiserxyz" }, as: :json
    assert_equal "Wegweiserxyz", file.readlines(chomp: true).first.split("\t").first
    assert WordStat.find_by(user: user, kind: "vocab", lemma: "Wegweiserxyz")
    assert_nil Learning::VocabCards.card_for("Wegweiserxyz", "en"), "no card before it has a translation"
    post "/nachschlagen", params: { lemma: "Wegweiserxyz", word: "Wegweiserxyz" }, as: :json
    assert_equal 1, file.readlines.size, "noted once"
    assert_equal "Wegweiserxyz", Content::Glossary.pending_noun("Wegweiserxyz")
    assert_nil Content::Glossary.pending_noun("Wegweiserxyz", first: true), "a sentence's first word only when known as a noun"
    assert_nil Content::Glossary.pending_noun("Dem")
  ensure
    FileUtils.rm_f(file) if file
  end

  test "verb forms find their infinitive" do
    assert_equal "notieren", Content::Glossary.resolve("notiert", "en").first
    assert_equal "arbeiten", Content::Glossary.resolve("gearbeitet", "en").first
  end

  test "the frequent words of the sentences have a translation (coverage, owner 2026-12-13)" do
    %w[ich mit nicht für sehr schon immer vielleicht Wahrheit gegangen].each do |w|
      assert Content::Glossary.resolve(w, "en"), "en: #{w}"
      assert Content::Glossary.resolve(w, "fr"), "fr: #{w}"
    end
    assert_equal "wars", Content::Glossary.lookup("Kriege", "en"), "a noun keeps its own entry, not the verb form spelled alike"
  end
end
