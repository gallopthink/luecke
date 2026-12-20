require "test_helper"
require "tmpdir"
require "fileutils"

# Loaders for data/grammar (docs/data-formats.md) and their error reporting.
class GrammarLoadersTest < Minitest::Test
  include GrammarSupport

  def test_registry_loads_every_file
    r = registry
    assert_operator r.lexicon.nouns.size, :>=, 500
    assert_operator r.lexicon.adjectives.size, :>=, 150
    assert_operator r.taxonomy.rcs.size, :>=, 150
    assert_operator r.frames.size, :>=, 500
    assert_operator r.seeds.all.size, :>=, 700
    assert_equal 34, r.rule_cards.rule_context_cards.size # + PREP.KASUS, WO.KOMPLEX (2026-12-20)
    assert_equal 10, r.rule_cards.government_cards.size
    assert_operator r.blocklist.entries.size, :>, 50
    assert_equal "ART.DAT", r.taxonomy.rc("ART.DAT.M.DEF").rule
  end

  def test_paradigm_cells
    p = registry.paradigms
    assert_equal "dem", p.article("def", "dat", "m")
    assert_equal "den", p.article("def", "dat", "pl")
    assert_equal [], p.article_forms("indef", "nom", "pl")
    assert_equal "keinen", p.article("neg", "dat", "pl")
    assert_equal "en", p.adj_ending("weak", "dat", "m")
    assert_equal "er", p.adj_ending("strong", "nom", "m")
    assert_equal "mixed", p.adjective_decl_after("indef")
    assert_equal [ "mir" ], p.pronoun(:personal, "1sg", "dat")
    assert_equal [ "meins", "meines" ], p.pronoun(:possessive, "mein", "nom", "n")
    assert_equal [ "eure" ], p.possessive_forms("euer", "nom", "f")
    assert_equal [ "euer" ], p.possessive_forms("euer", "nom", "m")
    assert_equal [ "dieses" ], p.demonstrative_forms("dieser", "gen", "m")
    assert_equal [], p.demonstrative_forms("jeder", "nom", "pl")
    assert_equal [ "alle" ], p.demonstrative_forms("alle", "nom", "pl")
  end

  def test_lexicon_queries
    lex = registry.lexicon
    mann = lex.noun("Mann")
    assert_equal "m", mann.gender
    assert_equal [ "Mannes", "Manns" ], mann.gen_sg
    assert lex.adjective("klein")
    assert lex.verb("geben")&.governs_case?("dat")
    assert lex.prep("mit")&.governs_case?("dat")
    assert lex.function_word?("man")
    people = lex.nouns_by(sem: "person", cefr_max: "A1")
    assert_operator people.size, :>, 5
    assert people.all? { |n| n.sem.include?("person") && n.cefr == "A1" }
  end

  def test_taxonomy_decision_table_is_unambiguous_and_complete_for_seed_facets
    tax = registry.taxonomy
    assert_equal "ART.DAT.M.DEF", tax.classify("word_class" => "art", "det_type" => "def", "case" => "dat", "gn" => "m")
    assert_nil tax.classify("word_class" => "noun", "phenomenon" => "nothing")
    assert_equal registry.taxonomy.rule("ART.DAT"), tax.rule(tax.rc("ART.DAT.M.DEF").rule)
    assert_equal "dativ", tax.topic_of("ART.DAT.M.DEF").id
    assert_empty tax.prerequisites("ART.NOM.M.DEF")
  end

  def test_topics_policy
    t = registry.topics
    assert t.domain("arbeit_meeting").work_related
    assert t.cliche?("Bahnhof")
    assert t.banned_frame?("Der Hund beißt den Mann.")
    refute t.banned_frame?("Wir schicken dem Kunden den Vertrag.")
    assert t.blocked_term?("das ist scheiße")
    assert_equal "A2", t.vocab_ceiling("A2")
    assert_equal 1, t.gap_extra_levels
  end

  def test_rule_cards
    rc = registry.rule_cards
    card = rc.card_for_rc("ART.DAT.M.DEF")
    assert_equal "ART.DAT", card.id
    refute card.reviewed?
    assert_equal "A1", rc.variant_for("ART.DAT", "A1")["cefr_min"]
    assert_equal "B1", rc.variant_for("ART.DAT", "B2")["cefr_min"]
    assert_operator rc.error_patterns("ART.DAT").size, :>=, 3
    registry.taxonomy.rcs.each { |r| assert_equal 1, rc.all.count { |c| c.covers?(r.code) }, "#{r.code} must be covered by exactly one card" }
  end

  def test_blocklist_matching_rules
    b = registry.blocklist
    assert b.blocked?("Nazi")
    assert b.blocked?("N4zi")
    assert b.match("Steam").nil?, "=team style entries must not match inside words"
    refute b.blocked?("Lena")
  end

  def test_frames_reach_every_rule_context
    fr = registry.frames
    framed = registry.taxonomy.rcs.reject { |rc| %w[verb syntax prep].include?(rc.attrs["word_class"]) } # werden, word order and choosing the preposition are seed-only
    # Genitiv personal pronouns ("Wir gedenken seiner") are elevated, rare German: no sentences on purpose (owner, 2026-12-06)
    framed = framed.reject { |rc| rc.code == "PRON.PERS.GEN.ALL" }
    framed.each { |rc| assert_operator fr.for_rc(rc.code).size, :>=, 12, "#{rc.code} has fewer than 12 frames" }
    cov = registry.frame_coverage
    framed.each { |rc| assert_equal cov.fetch(rc.code)["frames_total"], fr.for_rc(rc.code).size, "#{rc.code} disagrees with frame_coverage.yaml" }
  end

  def test_errors_are_collected_with_file_and_record
    with_data_copy do |dir|
      path = File.join(dir, "lexicon.yaml")
      File.write(path, File.read(path).sub("lemma: Kollege\n    gender: m", "lemma: Kollege\n    gender: x\n    bogus: 1"))
      e = assert_raises(Grammar::DataError) { Grammar::Lexicon.load(dir: dir) }
      assert(e.errors.any? { |m| m.include?("Kollege") && m.include?("gender") })
      assert(e.errors.any? { |m| m.include?("unknown key `bogus`") })
    end
  end

  def test_unknown_version_and_missing_file_are_rejected
    with_data_copy do |dir|
      File.write(File.join(dir, "topics.yaml"), File.read(File.join(dir, "topics.yaml")).sub("version: 1", "version: 2"))
      assert_raises(Grammar::DataError) { Grammar::Topics.load(dir: dir) }
      FileUtils.rm(File.join(dir, "paradigms.yaml"))
      assert_raises(Grammar::DataError) { Grammar::Paradigms.load(dir: dir) }
    end
  end

  def test_incomplete_paradigm_is_rejected
    with_data_copy do |dir|
      path = File.join(dir, "paradigms.yaml")
      File.write(path, File.read(path).sub("dat: {m: en, f: en, n: en, pl: en}", "dat: {m: en, f: en, n: en}"))
      e = assert_raises(Grammar::DataError) { Grammar::Paradigms.load(dir: dir) }
      assert(e.errors.any? { |m| m.include?("dat.pl") })
    end
  end

  def test_taxonomy_cycle_and_unknown_references
    raw = Grammar::Data.load("taxonomy")
    raw = Marshal.load(Marshal.dump(raw))
    a = raw["rule_contexts"].find { |r| r["code"] == "ART.DAT.M.DEF" }
    a["prerequisites"] = [ "ART.DAT.F.DEF" ]
    b = raw["rule_contexts"].find { |r| r["code"] == "ART.DAT.F.DEF" }
    b["prerequisites"] = [ "ART.DAT.M.DEF" ]
    a["parent"] = "NOPE"
    e = assert_raises(Grammar::DataError) { Grammar::Taxonomy.new(raw) }
    assert(e.errors.any? { |m| m.include?("cycle") })
    assert(e.errors.any? { |m| m.include?("unknown parent NOPE") })
  end

  def test_number_cues_ignore_ambiguous_kein
    raw = Marshal.load(Marshal.dump(Grammar::Data.load("number_cues")))
    raw["quantifiers"]["sg"] << "keine"
    cues = Grammar::NumberCues.new(raw)
    refute cues.quantifiers["sg"].include?("keine")
    assert_equal 1, cues.warnings.size
  end
end
