require "test_helper"

class Content::CorpusTest < ActiveSupport::TestCase
  setup { @extractor = Content::Corpus::Extractor.new }

  test "a phrase after a single-government preposition is proven by the engine" do
    hit = @extractor.extract("Das hat etwas mit diesem Problem zu tun.").first
    assert_equal "dat", hit.gap["case"]
    assert_equal({ "kind" => "prep", "id" => "mit" }, hit.trigger.slice("kind", "id"))
    assert_equal "diesem Problem", hit.surface
  end

  test "bis as a conjunction is not read as a preposition" do
    assert_empty @extractor.extract("Bis die Sitzung endete, bemerkte niemand, dass sie fehlte.").select { |h| h.trigger["id"] == "bis" }
  end

  test "a predicate noun after sein is not decided from the verb" do
    assert_empty @extractor.extract("Mein Vater ist ein schöner Mann.")
  end

  test "a single-case verb after a pronoun subject decides the case" do
    hit = @extractor.extract("Ich helfe dem Mann.").first
    assert_equal "dat", hit.gap["case"]
    assert_equal({ "kind" => "verb", "id" => "helfen" }, hit.trigger.slice("kind", "id"))
    assert_equal "akk", @extractor.extract("Wir sehen den Hund im Garten.").first.gap["case"]
  end

  test "haben before a participle is an auxiliary and decides nothing" do
    assert_empty @extractor.extract("Du hast deinen Patienten den Teufel ausgetrieben.").select { |h| h.trigger["id"] == "haben" }
  end

  test "misreads are skipped: participle after haben, um/ohne ... zu, time adverbials, separable verbs, modal mögen, lasst" do
    ids = ->(s) { @extractor.extract(s).map { |h| h.trigger["id"] } }
    assert_not_includes ids.("Ich habe den Zug verpasst."), "haben"
    assert_not_includes ids.("Er hat das Fenster kaputtgemacht."), "haben"
    assert_includes ids.("Ich habe einen Hund."), "haben"
    assert_not_includes ids.("Ich muss mich beeilen, um den Zug zu kriegen."), "um"
    assert_includes ids.("Rund um den Teich stehen Bäume."), "um"
    assert_not_includes ids.("Sie trinkt jeden Tag Tee."), "trinken"
    assert_not_includes ids.("Er nahm den Job an."), "nehmen"
    assert_not_includes ids.("Ich mag den Satz nicht übersetzen."), "mögen"
    assert_includes ids.("Ich mag den Herbst am liebsten."), "mögen"
    assert_equal "„sehen“ verlangt immer den Akkusativ: Das Objekt steht im Akkusativ.", @extractor.extract("Wir sehen den Hund im Garten.").first.trigger["text_de"]
  end

  test "label cue is accepted for every source (the number is shown under the gap) and must not be contradicted" do
    imp = Content::Corpus::Importer.new
    hit = @extractor.extract("Ich habe kein Geld für Lebensmittel.").first
    cand = imp.send(:candidate_for, hit, "1")
    assert_equal "label", cand.number_cue["kind"]
    corpus = Content::Validators::Context.new(registry: Grammar::Registry.current, source: :corpus, view: Content::PoolView.new)
    assert Content::Validators::Pipeline.run(cand, corpus).ok?
    mock = Content::Validators::Context.new(registry: Grammar::Registry.current, source: :mock, view: Content::PoolView.new)
    assert Content::Validators::Pipeline.run(cand, mock).ok?
  end

  test "served corpus exercise carries the number label, others do not" do
    ex = Exercise.new(source: "corpus", gap: { "number" => "pl" })
    assert_equal "pl", Content::Exercises.number_label(ex)
    assert_nil Content::Exercises.number_label(Exercise.new(source: "mock", gap: { "number" => "pl" }))
  end

  test "genitive attribute trigger text names the noun before the gap" do
    assert_equal "Die Lücke gehört zu „Menge“ und sagt, wessen Menge (von wem oder wovon). Ein Nomen, das so zu einem anderen Nomen gehört, steht im Genitiv.",
                 Content::Corpus::Importer.genitive_text("Dort findet man eine Menge")
    assert_nil Content::Corpus::Importer.genitive_text("Wir sprechen"), "no noun before the gap: no such line"
  end

  test "personal pronoun: a one-case form after a single-case verb or preposition becomes the gap, the chip is the person" do
    px = Content::Corpus::PronounExtractor.new
    hit = px.extract("Ich helfe ihm gern.").first
    assert_equal({ "type" => "pron", "pron_type" => "personal", "case" => "dat", "person" => "3sg_m" }, hit.gap)
    assert_equal "verb", hit.trigger["kind"]
    assert_equal "Ich helfe", hit.before
    prep = px.extract("Wir sprechen später mit ihnen.").first
    assert_equal %w[dat 3pl], prep.gap.values_at("case", "person")
    assert_equal "prep", prep.trigger["kind"]
    assert_equal "Ihnen", px.extract("Ich bin stolz darauf, mit Ihnen zu arbeiten.").first.surface
  end

  test "personal pronoun: ambiguous forms and reflexive uses are not taken" do
    px = Content::Corpus::PronounExtractor.new
    assert_empty px.extract("Ich sehe sie im Garten.")      # sie: 3sg_f or 3pl
    assert_empty px.extract("Ich schäme mich sehr.")        # reflexive, not the personal rule-context
    assert_empty px.extract("Er hat ihr geholfen.")         # ihr: 3sg_f dat, but also nom 2pl
  end

  test "reflexive pronoun: the subject gives the person, the verb the case" do
    px = Content::Corpus::PronounExtractor.new
    hit = px.extract("Wir freuen uns sehr.").first
    assert_equal({ "type" => "pron", "pron_type" => "reflexive", "case" => "akk", "person" => "1pl" }, hit.gap)
    assert_equal "sich_freuen", hit.trigger["id"]
    assert_equal %w[dat 1sg], px.extract("Ich wünsche mir einen Hund.").first.gap.values_at("case", "person")
    assert_equal "3sg_m", px.extract("Er freut sich auf das Wochenende.").first.gap["person"]
    assert_equal "3sg_f", px.extract("Sie freut sich auf das Wochenende.").first.gap["person"]
    assert_equal "3pl", px.extract("Sie freuen sich auf das Wochenende.").first.gap["person"]
    assert_empty px.extract("Wir waschen uns die Füße.") # waschen: akk or dat, not decided
  end

  test "pronoun candidates pass the pipeline as corpus items" do
    px = Content::Corpus::PronounExtractor.new
    imp = Content::Corpus::Importer.new
    %w[Ich\ helfe\ ihm\ gern. Wir\ sprechen\ später\ mit\ ihnen. Wir\ freuen\ uns\ sehr.].each do |sentence|
      sentence = sentence.delete("\\")
      hit = px.extract(sentence).first
      cand = imp.send(:pronoun_candidate, hit, "1")
      ctx = Content::Validators::Context.new(registry: Grammar::Registry.current, source: :corpus, view: Content::PoolView.new)
      report = Content::Validators::Pipeline.run(cand, ctx)
      assert report.ok?, "#{sentence}: #{report.reason}"
      assert report.derived[:primary_rc].to_s.start_with?("PRON."), sentence
    end
  end
end
