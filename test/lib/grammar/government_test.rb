require "test_helper"

# Case-government cards ("Warum dieser Kasus?") and the trigger -> card mapping (data/grammar/government.yaml).
class GrammarGovernmentTest < Minitest::Test
  include GrammarSupport

  def gov = registry.government

  def resolve(kind, id, kase) = gov.card_id_for(kind: kind, id: id, kase: kase)

  def test_ten_government_cards_cover_no_rule_context
    cards = registry.rule_cards.government_cards
    assert_equal %w[GOV.ERKENNEN GOV.PREP.AKK GOV.PREP.DAT GOV.PREP.GEN GOV.PREP.WECHSEL GOV.VERB.AKK GOV.VERB.DAT GOV.VERB.DATAKK GOV.VERB.FEST GOV.VERB.GEN], cards.map(&:id).sort
    cards.each do |c|
      assert_empty c.covers, c.id
      refute c.reviewed?, "#{c.id} ships unreviewed"
      assert c.variants.any? { |v| v["cefr_min"] == "A1" }, "#{c.id} has an A1 variant"
      assert c.error_patterns.any?, "#{c.id} has error patterns"
      c.variants.each { |v| assert_operator Array(v["examples"]).size, :>=, 2 if v["table"].nil? }
    end
  end

  def test_every_listed_verb_and_preposition_exists_and_governs_the_card_case
    registry.rule_cards.government_cards.each do |c|
      kase = c.lex["case"]
      Array(c.lex["verbs"]).each do |id|
        verb = registry.lexicon.verb(id)
        assert verb, "#{c.id}: verb #{id} in the lexicon"
        assert verb.governs_case?(kase), "#{c.id}: #{id} governs #{kase}" if kase
      end
      Array(c.lex["preps"]).each do |id|
        prep = registry.lexicon.prep(id)
        assert prep, "#{c.id}: preposition #{id} in the lexicon"
        assert prep.governs_case?(kase), "#{c.id}: #{id} governs #{kase}" if kase
      end
    end
  end

  def test_requested_words_are_listed
    lex = ->(id) { registry.rule_cards.find(id).lex }
    assert_includes lex.("GOV.PREP.AKK")["preps"], "entlang"
    assert_includes lex.("GOV.PREP.AKK")["preps"], "bis"
    assert_equal %w[durch für gegen ohne um bis entlang].sort, lex.("GOV.PREP.AKK")["preps"].sort
    %w[aus bei mit nach seit von zu gegenüber ab].each { |p| assert_includes lex.("GOV.PREP.DAT")["preps"], p }
    %w[wegen trotz während statt innerhalb außerhalb aufgrund].each { |p| assert_includes lex.("GOV.PREP.GEN")["preps"], p }
    %w[helfen danken gehören gefallen folgen antworten glauben zuhören begegnen passen schmecken fehlen].each { |v| assert_includes lex.("GOV.VERB.DAT")["verbs"], v }
    %w[geben zeigen schicken empfehlen erklären].each { |v| assert_includes lex.("GOV.VERB.DATAKK")["verbs"], v }
    assert_equal %w[an auf hinter in neben über unter vor zwischen].sort, lex.("GOV.PREP.WECHSEL")["preps"].sort
  end

  def test_the_pairs_of_the_wechselpraepositionen_card_are_stated
    text = registry.rule_cards.find("GOV.PREP.WECHSEL").variants.flat_map { |v| v["table"].to_a.flat_map { |t| t.is_a?(Hash) ? t.values : [ t ] } }.flatten.join(" ")
    %w[liegt lege steht stelle hängt hänge sitzt setzt].each { |w| assert_includes text, w }
  end

  def test_triggers_resolve_by_kind_id_and_case
    assert_equal "GOV.VERB.DAT", resolve("verb", "helfen", "dat")
    assert_equal "GOV.VERB.DAT", resolve("verb", "gefallen", "dat")
    assert_equal "GOV.ERKENNEN", resolve("verb", "gefallen", "nom"), "the subject of a dative verb is a nominative"
    assert_equal "GOV.VERB.AKK", resolve("verb", "brauchen", "akk")
    assert_equal "GOV.VERB.AKK", resolve("verb", "sich_freuen", "akk"), "reflexive pronoun in the accusative"
    assert_equal "GOV.VERB.DATAKK", resolve("verb", "geben", "dat")
    assert_equal "GOV.VERB.DATAKK", resolve("verb", "geben", "akk")
    assert_equal "GOV.VERB.DATAKK", resolve("verb", "sich_waschen", "dat"), "dative reflexive pronoun next to an accusative object"
    assert_equal "GOV.VERB.GEN", resolve("verb", "gedenken", "gen")
    assert_equal "GOV.ERKENNEN", resolve("verb", "sein", "nom")
    assert_equal "GOV.PREP.AKK", resolve("prep", "für", "akk")
    assert_equal "GOV.PREP.DAT", resolve("prep", "mit", "dat")
    assert_equal "GOV.PREP.GEN", resolve("prep", "wegen", "gen")
    assert_equal "GOV.PREP.WECHSEL", resolve("prep", "in", "dat")
    assert_equal "GOV.PREP.WECHSEL", resolve("prep", "in", "akk")
    assert_equal "GOV.ERKENNEN", resolve("construction", "subjekt", "nom")
    assert_equal "GOV.ERKENNEN", resolve("construction", "genitivattribut", "gen")
    assert_equal "GOV.ERKENNEN", resolve("construction", "relativsatz", "akk")
    assert_equal "GOV.VERB.FEST", resolve("construction", "sprechen_ueber", "akk")
    assert_equal "GOV.VERB.AKK", resolve("construction", "kritisieren", "akk"), "construction without override: by case"
    assert_equal "GOV.PREP.GEN", resolve("construction", "mangels", "gen")
    assert_equal "GOV.VERB.DATAKK", resolve("construction", "sich_holen", "dat")
  end

  def test_every_seed_and_frame_trigger_resolves_to_a_government_card
    ids = registry.rule_cards.government_cards.map(&:id)
    (registry.seeds.all.reject { |s| %w[verb order].include?(s.gap["type"]) }.map { |s| [ s.id, s.trigger, s.gap["case"] ] } + registry.frames.all.map { |f| [ f.id, f.trigger, f.gap["case"] ] }).each do |id, t, kase|
      found = resolve(t["kind"], t["id"], kase)
      assert_includes ids, found, "#{id}: #{t['kind']}:#{t['id']} (#{kase}) -> #{found.inspect}"
    end
  end

  def test_a_verb_trigger_never_points_to_a_card_whose_case_it_does_not_govern
    registry.seeds.all.select { |s| s.trigger["kind"] == "verb" }.each do |s|
      card = resolve("verb", s.trigger["id"], s.gap["case"])
      verb = registry.lexicon.verb(s.trigger["id"])
      expected = { "GOV.VERB.DAT" => "dat", "GOV.VERB.AKK" => "akk", "GOV.VERB.GEN" => "gen" }[card]
      assert verb.governs_case?(expected), "#{s.id}: #{card} for #{verb.id}" if expected
    end
  end

  def test_every_rule_context_card_points_to_existing_government_cards
    gov_ids = registry.rule_cards.government_cards.map(&:id)
    registry.rule_cards.rule_context_cards.each do |c|
      assert c.see_also.any?, "#{c.id} has a Warum-dieser-Kasus pointer"
      c.see_also.each { |id| assert_includes gov_ids, id, "#{c.id} -> #{id}" }
    end
    assert_equal "GOV.VERB.DAT", registry.rule_cards.find("ART.DAT").see_also.first
    assert_includes registry.rule_cards.find("ART.AKK").see_also, "GOV.PREP.AKK"
    assert_includes registry.rule_cards.find("PRON.REFL.DAT").see_also, "GOV.VERB.DATAKK"
  end

  def test_unknown_card_key_in_the_map_is_a_load_error
    with_data_copy do |dir|
      file = File.join(dir, "government.yaml")
      File.write(file, File.read(file).sub("nom: erkennen", "nom: gibt_es_nicht"))
      assert_raises(Grammar::DataError) { Grammar::Government.load(dir: dir, lexicon: registry.lexicon) }
    end
  end
end
