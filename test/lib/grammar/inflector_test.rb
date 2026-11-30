require "test_helper"

# The Inflector is the source of truth for answer keys (AC-10). Golden cells + every seed recomputed.
class GrammarInflectorTest < Minitest::Test
  include GrammarSupport

  def infl(h) = inflector.inflect(h)

  # --- AC-10: all seeds -------------------------------------------------------------------------
  def test_every_seed_answer_chips_and_rule_contexts_are_recomputed
    seeds = registry.seeds.all
    assert_operator seeds.size, :>=, 900 # 950 minus the seeds whose only second clause was a filler reason (ids are not reused)
    failures = []
    seeds.each do |s|
      r = infl(s.gap)
      codes = inflector.rc_codes(r)[:codes]
      failures << "#{s.id}: answers #{s.answers} != #{r.variants}" unless r.variants == s.answers
      failures << "#{s.id}: rc #{s.rc} != #{codes}" unless codes.sort == s.rc.sort
      failures << "#{s.id}: primary #{s.primary} not derived" unless codes.include?(s.primary)
      failures << "#{s.id}: chips #{s.chips.inspect} are not the answer chips #{r.chips.inspect}" if s.chips && s.chips.sort != r.chips.sort
    rescue Grammar::InflectionError, Grammar::DataError => e
      failures << "#{s.id}: #{e.message}"
    end
    assert_empty failures.first(10), "#{failures.size} seed mismatches"
  end

  # --- golden paradigm cells ----------------------------------------------------------------------
  ARTICLE_GOLDEN = {
    %w[def nom m] => "der", %w[def akk m] => "den", %w[def dat m] => "dem", %w[def gen m] => "des",
    %w[def nom f] => "die", %w[def akk f] => "die", %w[def dat f] => "der", %w[def gen f] => "der",
    %w[def nom n] => "das", %w[def akk n] => "das", %w[def dat n] => "dem", %w[def gen n] => "des",
    %w[def nom pl] => "die", %w[def akk pl] => "die", %w[def dat pl] => "den", %w[def gen pl] => "der",
    %w[indef nom m] => "ein", %w[indef akk m] => "einen", %w[indef dat f] => "einer", %w[indef gen n] => "eines",
    %w[neg nom pl] => "keine", %w[neg dat pl] => "keinen", %w[neg gen pl] => "keiner", %w[neg akk m] => "keinen"
  }.freeze

  def test_article_cells_through_the_inflector
    nouns = { "m" => "Mann", "f" => "Frau", "n" => "Kind" }
    ARTICLE_GOLDEN.each do |(dt, kase, gn), expected|
      next if gn == "pl" && dt == "indef"

      noun = gn == "pl" ? "Frau" : nouns.fetch(gn)
      r = infl(np(kase, gn == "pl" ? "pl" : "sg", noun, det: dt))
      assert_equal expected, r.variants.first.split.first, "#{dt} #{kase} #{gn}"
    end
  end

  ADJ_GOLDEN = {
    %w[def nom m] => "e", %w[def akk m] => "en", %w[def dat f] => "en", %w[def gen pl] => "en", %w[def nom pl] => "en",
    %w[indef nom m] => "er", %w[indef nom n] => "es", %w[indef akk n] => "es", %w[indef dat m] => "en",
    %w[none nom m] => "er", %w[none dat m] => "em", %w[none dat f] => "er", %w[none gen m] => "en", %w[none gen f] => "er", %w[none nom pl] => "e",
    %w[none gen pl] => "er", %w[none dat pl] => "en", %w[neg nom pl] => "en", %w[poss akk f] => "e", %w[dem gen n] => "en"
  }.freeze

  def test_adjective_endings_follow_the_determiner_type
    ADJ_GOLDEN.each do |(dt, kase, gn), ending|
      pl = gn == "pl"
      mass = { "m" => "Strom", "f" => "Verantwortung", "n" => "Feedback" }
      sing = dt == "none" ? mass : { "m" => "Mann", "f" => "Frau", "n" => "Kind" }
      noun = pl ? "Kollege" : sing.fetch(gn)
      det = dt == "poss" ? { det: "poss", det_lemma: "mein" } : dt == "dem" ? { det: "dem", det_lemma: "dieser" } : { det: dt }
      r = infl(np(kase, pl ? "pl" : "sg", noun, adj: [ "klein" ], **det))
      adj = r.variants.first.split[dt == "none" ? 0 : 1]
      assert_equal "klein#{ending}", adj, "#{dt} #{kase} #{gn}"
    end
  end

  def test_pronoun_cells
    assert_equal [ "mir" ], infl("type" => "pron", "pron_type" => "personal", "person" => "1sg", "case" => "dat").variants
    assert_equal [ "ihnen" ], infl("type" => "pron", "pron_type" => "personal", "person" => "3pl", "case" => "dat").variants
    assert_equal [ "Ihnen" ], infl("type" => "pron", "pron_type" => "personal", "person" => "formal", "case" => "dat").variants
    assert_equal [ "ich" ], infl("type" => "pron", "pron_type" => "personal", "person" => "1sg", "case" => "dat").chips.map { |c| c }
    r = infl("type" => "pron", "pron_type" => "reflexive", "person" => "3sg_m", "case" => "akk")
    assert_equal [ "sich" ], r.variants
    assert_equal [ "er" ], r.chips
    r = infl("type" => "pron", "pron_type" => "relative", "gn" => "f", "case" => "gen")
    assert_equal [ "deren" ], r.variants
    assert_equal [ "die" ], r.chips, "relative pronoun chip = nominative of the antecedent's gender"
    assert_equal [ "denen" ], infl("type" => "pron", "pron_type" => "relative", "gn" => "pl", "case" => "dat").variants
    r = infl("type" => "pron", "pron_type" => "possessive", "lemma" => "mein", "gn" => "m", "case" => "nom")
    assert_equal [ "meiner" ], r.variants
    assert_equal [ "mein" ], r.chips
    assert_equal [ "meins", "meines" ], infl("type" => "pron", "pron_type" => "possessive", "lemma" => "mein", "gn" => "n", "case" => "nom").variants
    assert_equal [ "derer", "deren" ].sort, infl("type" => "pron", "pron_type" => "demonstrative", "gn" => "pl", "case" => "gen").variants.sort
  end

  def test_word_order_gap
    g = { "type" => "order", "kind" => "ns_konj", "words" => %w[weil ich krank bin], "alts" => [] }
    r = infl(g)
    assert_equal [ "weil ich krank bin" ], r.variants
    assert_equal %w[weil ich krank bin], r.chips
    assert_equal [ "WO.NS.KONJ" ], inflector.rc_codes(r)[:codes]
    alt = infl(g.merge("kind" => "klammer", "words" => %w[hat die Mail gestern geschickt], "alts" => [ %w[hat gestern die Mail geschickt] ]))
    assert_equal [ "hat die Mail gestern geschickt", "hat gestern die Mail geschickt" ], alt.variants
    assert_raises(Grammar::InflectionError) { infl(g.merge("alts" => [ %w[weil ich krank] ])) }
  end

  def test_interrogative_and_indefinite_pronouns
    q = ->(c) { { "type" => "pron", "pron_type" => "interrogative", "case" => c } }
    assert_equal({ "nom" => ["wer"], "akk" => ["wen"], "dat" => ["wem"], "gen" => ["wessen"] }, %w[nom akk dat gen].to_h { |c| [ c, infl(q.(c)).variants ] })
    assert_equal [ "wer" ], infl(q.("dat")).chips
    assert_equal [ "PRON.INT.DAT" ], inflector.rc_codes(q.("dat"))[:codes]
    i = ->(lemma, c, gn = nil) { { "type" => "pron", "pron_type" => "indefinite", "lemma" => lemma, "case" => c, "gn" => gn }.compact }
    assert_equal [ "einen" ], infl(i.("man", "akk")).variants
    assert_equal [ "einem" ], infl(i.("man", "dat")).variants
    assert_equal [ "man" ], infl(i.("man", "dat")).chips
    assert_equal [ "PRON.INDEF.MAN.AKK" ], inflector.rc_codes(i.("man", "akk"))[:codes]
    assert_equal %w[jemanden jemand].sort, infl(i.("jemand", "akk")).variants.sort, "the short form is common in speech"
    assert_equal %w[niemandem niemand].sort, infl(i.("niemand", "dat")).variants.sort
    assert_equal [ "PRON.INDEF.JEMAND.DAT" ], inflector.rc_codes(i.("niemand", "dat"))[:codes]
    assert_equal %w[eins eines].sort, infl(i.("einer", "akk", "n")).variants.sort
    assert_equal [ "welche" ], infl(i.("einer", "akk", "pl")).variants
    assert_equal [ "keinen" ], infl(i.("keiner", "dat", "pl")).variants
    assert_equal [ "kein" ], infl(i.("keiner", "akk", "f")).chips, "chip = bare article word, never the answer"
    assert_equal [ "ein" ], infl(i.("einer", "nom", "m")).chips
    assert_equal [ "PRON.INDEF.EINER.AKK" ], inflector.rc_codes(i.("keiner", "akk", "m"))[:codes]
    assert_raises(StandardError) { infl(i.("einer", "akk")) } # einer / keiner need the gender of the noun they stand for
  end

  # --- nouns ------------------------------------------------------------------------------------
  def test_noun_forms_and_variants
    assert_equal [ "des Mannes", "des Manns" ], infl(np("gen", "sg", "Mann")).variants
    assert_equal [ "den Männern" ], infl(np("dat", "pl", "Mann")).variants
    assert_equal [ "den Kindern" ], infl(np("dat", "pl", "Kind")).variants
    assert_equal [ "den Kollegen" ], infl(np("dat", "pl", "Kollege")).variants, "plural already on -n: no extra -n"
    assert_equal [ "den Autos" ], infl(np("dat", "pl", "Auto")).variants, "plural on -s: no extra -n"
    assert_equal [ "dem Kunden" ], infl(np("dat", "sg", "Kunde")).variants
    assert_equal [ "dem Studenten" ], infl(np("dat", "sg", "Student")).variants
    assert_equal [ "des Namens" ], infl(np("gen", "sg", "Name")).variants
    assert_equal [ "den Herrn" ], infl(np("akk", "sg", "Herr")).variants
    assert_equal [ "der Frau" ], infl(np("gen", "sg", "Frau")).variants
    assert_equal [ "der Mann" ], infl(np("nom", "sg", "Mann")).variants.map { |v| v.sub("der ", "der ") }
  end

  def test_facets_and_tags
    r = infl(np("dat", "pl", "Kollegin", adj: [ "neu" ]))
    assert_equal [ "den neuen Kolleginnen" ], r.variants
    codes = inflector.rc_codes(r)
    assert_equal %w[ART.DAT.PL.DEF ADJ.DAT.PL.WEAK NOUN.PL.NEN], codes[:codes]
    assert_equal [ [ "ART.DAT.PL.DEF" ], [ "ADJ.DAT.PL.WEAK" ], [ "NOUN.PL.NEN" ] ], codes[:by_token].values
    r = infl(np("dat", "pl", "Kind"))
    assert_includes inflector.rc_codes(r)[:codes], "NOUN.DATPL.N"
    assert_equal [ [ "ART.DAT.PL.DEF" ], [ "NOUN.PL.ER", "NOUN.DATPL.N" ] ], inflector.rc_codes(r)[:by_token].values
    assert_includes inflector.rc_codes(infl(np("dat", "sg", "Kunde")))[:codes], "NOUN.NDECL.DAT"
    refute_includes inflector.rc_codes(infl(np("dat", "sg", "Kunde")))[:codes], "NOUN.GEN.SG.S"
    assert_includes inflector.rc_codes(infl(np("gen", "sg", "Mann")))[:codes], "NOUN.GEN.SG.S"
  end

  def test_chips_are_base_forms_in_answer_order
    r = infl(np("dat", "sg", "Mann", adj: [ "klein" ]))
    assert_equal %w[der klein Mann], r.chips
    r = infl(np("akk", "sg", "Freundin", det: "poss", det_lemma: "mein"))
    assert_equal %w[meine Freundin], r.chips
    r = infl(np("nom", "pl", "Kollege", det: "none", adj: [ "neu" ]))
    assert_equal [ "neu", "Kollege" ], r.chips
    assert_equal [ "neue Kollegen" ], r.variants
  end

  def test_two_adjectives_take_the_same_ending
    r = infl(np("dat", "sg", "Kind", adj: %w[klein neu]))
    assert_equal [ "dem kleinen neuen Kind" ], r.variants
  end

  def test_trap_flag
    assert infl(np("nom", "sg", "Frau")).trap, "feminine nom = akk"
    assert infl(np("dat", "sg", "Kunde")).trap, "n-declension"
    assert infl(np("dat", "pl", "Mann")).trap, "umlaut plural"
    refute infl(np("dat", "sg", "Mann")).trap
  end

  def test_token_info_stems
    info = infl(np("dat", "sg", "Kunde", adj: [ "neu" ])).token_info
    assert_equal %w[det adj noun], info.map { |t| t["role"] }
    assert_equal 2, info[0]["stem_len_fold"]
    assert_equal 3, info[1]["stem_len_fold"]
    assert_equal 4, info[2]["stem_len_fold"], "lemma-final -e belongs to the suffix zone"
    assert_equal "Kunden", info[2]["form"]
  end

  def test_impossible_combinations_raise
    assert_raises(Grammar::InflectionError) { infl(np("nom", "pl", "Kollege", det: "indef")) }
    assert_raises(Grammar::InflectionError) { infl(np("nom", "sg", "Mann", det: "none")) }
    assert_raises(Grammar::InflectionError) { infl(np("nom", "pl", "Verantwortung")) } # singular only
    assert_raises(Grammar::InflectionError) { infl(np("nom", "sg", "Gibtesnicht")) }
    assert_raises(Grammar::InflectionError) { infl(np("nom", "pl", "Kollege", det: "dem", det_lemma: "jeder")) }
    assert_raises(Grammar::InflectionError) { infl("type" => "pron", "pron_type" => "reflexive", "person" => "1sg", "case" => "nom") }
    assert_raises(Grammar::InflectionError) { infl("type" => "np", "case" => "xx") }
  end

  def test_singular_only_noun_with_zero_article
    r = infl(np("nom", "sg", "Verantwortung", det: "none", adj: [ "groß" ]))
    assert_equal [ "große Verantwortung" ], r.variants
  end

  # --- reverse index ----------------------------------------------------------------------------
  def test_known_form_index_covers_lexicon_paradigms_and_function_words
    %w[kleine kleinen Mann Man man den dem Mäuse maeuse Kunden Freundinnen mein meinen dessen mir ihnen].each do |w|
      assert inflector.known_form?(w), "#{w} should be known"
    end
    %w[Freundinn kleinn Manm Kudnen qwxyz].each { |w| refute inflector.known_form?(w), "#{w} should not be known" }
  end

  def test_analyze_returns_lemma_and_facets
    a = inflector.analyze("den", hint_lemma: "der")
    assert(a.any? { |x| x.facets.first == { "word_class" => "art", "det_type" => "def", "case" => "akk", "gn" => "m" } })
    a = inflector.analyze("kleine")
    assert(a.all? { |x| x.lemma == "klein" })
    assert(a.any? { |x| x.facets.first["decl"] == "weak" && x.facets.first["case"] == "nom" })
    assert_empty inflector.analyze("qwxyz")
  end

  def test_gap_spec_roundtrip_and_validation
    h = np("dat", "sg", "Mann", adj: [ "klein" ])
    assert_equal h, Grammar::GapSpec.parse(h).to_h
    assert_equal h, Grammar::GapSpec.parse(h.transform_keys(&:to_sym)).to_h
    assert_raises(Grammar::GapSpec::Invalid) { Grammar::GapSpec.parse("type" => "np", "case" => "dat", "number" => "sg", "det" => { "type" => "poss" }, "noun" => "Mann") }
    assert_raises(Grammar::GapSpec::Invalid) { Grammar::GapSpec.parse("type" => "pron", "pron_type" => "personal", "case" => "dat") }
  end
end
