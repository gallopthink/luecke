require "test_helper"

# QA D-12: mock sentences must not carry bolted-on tail clauses that say something odd about the gap noun.
class Content::PlausibilityTest < ActiveSupport::TestCase
  setup do
    @reg = Grammar::Registry.current
    @rules = Content::Plausibility.new(lexicon: @reg.lexicon, tails: @reg.tails)
  end

  def gap(noun, adj: [], det: "def", number: "sg", kase: "dat") = { "type" => "np", "noun" => noun, "adj" => adj, "det" => det, "number" => number, "case" => kase }

  def frame(id) = @reg.frames.find(id)

  test "a denn or weil clause that only praises the noun is rejected, a relative clause with a concrete property is fine" do
    helfen = frame("dat.helfen.team.sg.01")
    assert_match(/tail_bland_reason/, @rules.tail_problem(gap("Chef"), "Wir helfen dem Chef, denn er ist sehr nett", helfen))
    assert_match(/tail_bland_reason/, @rules.tail_problem(gap("Student"), "Wir helfen dem Studenten, weil er nett ist", helfen))
    assert_nil @rules.tail_problem(gap("Student"), "Wir helfen dem Studenten, der neu hier ist,", helfen)
  end

  test "filler and non-sequitur clauses are rejected for every noun" do
    [ "Wir loben den Chef, der heute Zeit hat,", "Wir loben den Chef, der oft gefragt ist,", "Wir sehen das Handy, das für uns wichtig ist,",
     "Wir sehen das Handy, das sehr nett ist,", "Wir sehen das Handy, das noch offen ist," ].each do |text|
      noun = text.include?("Chef") ? "Chef" : "Handy"
      assert @rules.tail_problem(gap(noun, kase: "akk"), text), text
    end
  end

  test "a person clause is not repeated by a trait adjective, and not said about a child as an expert" do
    assert_match(/tail_repeats_trait/, @rules.tail_problem(gap("Kollege", adj: [ "freundlich" ], kase: "akk"), "Wir loben den freundlichen Kollegen, der sehr nett ist,"))
    assert @rules.tail_problem(gap("Kollege", adj: [ "erfahren" ], kase: "akk"), "Wir loben den erfahrenen Kollegen, der neu hier ist,")
  end

  test "adjectives that read as jokes or bad news are not offered" do
    noun = ->(id) { @reg.lexicon.noun(id) }
    refute @rules.adjective_fits?(@reg.lexicon.adjective("lustig"), noun.("Datei"))
    refute @rules.adjective_fits?(@reg.lexicon.adjective("schnell"), noun.("Konzert"))
    refute @rules.adjective_fits?(@reg.lexicon.adjective("stark"), noun.("Milch"))
    refute @rules.adjective_fits?(@reg.lexicon.adjective("kostenlos"), noun.("Absturz"))
    refute @rules.adjective_fits?(@reg.lexicon.adjective("billig"), noun.("Käse"))
  end

  test "generated mock sentences keep only the listed tail clauses" do
    gen = Content::Generators::Mock.new(registry: @reg)
    planner = Content::SpecPlanner.new(registry: @reg, view: Content::Validators::EmptyView.new)
    texts = []
    @reg.taxonomy.rcs.reject { |rc| %w[verb syntax].include?(rc.attrs["word_class"]) }.map(&:code).shuffle(random: Random.new(5)).first(30).each_with_index do |code, i|
      spec = planner.for_rc(code, specs: 1, count: 5, seed: 500 + i).first or next
      gen.generate(spec).candidates.each { |c| texts << "#{c.sentence_before} #{c.claimed_answers.first} #{c.sentence_after}" }
    end
    assert_operator texts.size, :>=, 60
    banned = [ "heute Zeit", "oft gefragt", "immer pünktlich", "für uns wichtig", "uns allen bekannt", "für uns neu", "sehr gut ist", "sehr wichtig", "oft ein Thema" ]
    texts.each { |t| banned.each { |b| refute_includes t, b, t } }
  end

  test "mass nouns and temperature nouns take no task or temperature adjectives (user reports: kalter Lärm, schwierige Ruhe)" do
    kalt = @reg.lexicon.adjective("kalt")
    schwierig = @reg.lexicon.adjective("schwierig")
    assert_not @rules.adjective_fits?(kalt, @reg.lexicon.noun("Lärm"))
    assert_not @rules.adjective_fits?(kalt, @reg.lexicon.noun("Kälte"))
    assert_not @rules.adjective_fits?(schwierig, @reg.lexicon.noun("Ruhe"))
    assert_not @rules.adjective_fits?(schwierig, @reg.lexicon.noun("Stress"))
    assert @rules.adjective_fits?(@reg.lexicon.adjective("hoch"), @reg.lexicon.noun("Stress"))
    assert @rules.adjective_fits?(@reg.lexicon.adjective("groß"), @reg.lexicon.noun("Ruhe"))
  end
end

class ContentPlausibilityRepeatedNounTest < ActiveSupport::TestCase
  test "a gap noun that already stands in the sentence is rejected" do
    assert Content::Plausibility.noun_repeated?("Sofa", "Im Wohnzimmer steht  neben dem Sofa.")
    assert Content::Plausibility.noun_repeated?("Kind", "Die Mutter hilft dem Kinde nicht.")
    assert_not Content::Plausibility.noun_repeated?("Sofa", "Im Wohnzimmer steht  neben dem Tisch.")
    assert_not Content::Plausibility.noun_repeated?("Rat", "Wir treffen uns heute Abend.")
  end
  test "per-noun allowlists (data/grammar/noun_fit.yaml): only natural adjectives and tails" do
    adj = ->(l) { @reg.lexicon.adjective(l) }
    noun = ->(id) { @reg.lexicon.noun(id) }
    refute @rules.adjective_fits?(adj.("gut"), noun.("Grippe"))
    assert @rules.adjective_fits?(adj.("schwer"), noun.("Grippe"))
    refute @rules.adjective_fits?(adj.("heiß"), noun.("Schnee"))
    refute @rules.adjective_fits?(adj.("cool"), noun.("Balkon"))
    refute @rules.adjective_fits?(adj.("klein"), noun.("Kollege"))
    assert @rules.adjective_fits?(adj.("klein"), noun.("Bruder"))
    assert_empty @rules.adjectives_for(noun.("Heimweh"), level: 5)
    assert_match(/tail_not_for_noun/, @rules.tail_problem(gap("Stress", kase: "akk"), "Wir vermeiden ___, der sehr nützlich ist."))
    assert_match(/tail_not_for_noun/, @rules.tail_problem(gap("Paket", kase: "akk"), "Wir kaufen ___, das uns gut gefällt."))
  end
  test "determiners: no jeder, mein only with nouns one has, no dieser/ein for kinship, kein only after having/getting verbs" do
    det = ->(type, lemma = nil) { lemma ? { "type" => type, "lemma" => lemma } : { "type" => type } }
    np = ->(noun, d, kase = "akk") { { "type" => "np", "noun" => noun, "adj" => [], "det" => d, "number" => "sg", "case" => kase } }
    assert_equal "det_jeder", @rules.determiner_problem(np.("Zutat", det.("dem", "jeder"), "nom"), nil)
    assert_nil @rules.determiner_problem(np.("Zutat", det.("dem", "dieser"), "nom"), nil)
    assert_match(/det_possessive_not_for/, @rules.determiner_problem(np.("Mitglied", det.("poss", "mein")), nil))
    assert_nil @rules.determiner_problem(np.("Kollege", det.("poss", "mein")), nil)
    assert_match(/det_kinship/, @rules.determiner_problem(np.("Schwester", det.("dem", "dieser"), "nom"), nil))
    assert_match(/det_kinship/, @rules.determiner_problem(np.("Tochter", det.("indef"), "nom"), nil))
    subjekt = @reg.frames.all.find { |f| f.gap["type"] == "np" && f.trigger["id"] == "subjekt" && Array(f.gap["det"]).include?("neg") }
    assert_equal "det_kein_here", @rules.determiner_problem(np.("Kollege", det.("neg"), "nom"), subjekt) if subjekt
  end
end
