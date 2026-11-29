require "test_helper"

# Owner decision A-37 (docs/00-assumptions.md): the determiner chip is ALWAYS the plain nominative singular form of the
# noun's own gender, never an inflected or gender-neutral stand-in (exceptions: bare kein/mein in the plural, and jede/diese/welche for the jeder-type demonstratives, which must not show the -r). Reported item: "hinter ___ Lampe" showed "der, Lampe".
class GrammarChipRuleTest < ActiveSupport::TestCase
  include GrammarSupport

  NOUNS = { "m" => "Mann", "f" => "Lampe", "n" => "Kind" }.freeze
  CHIPS = {
    [ "def", nil ] => { "m" => "der", "f" => "die", "n" => "das" },
    [ "indef", nil ] => { "m" => "ein", "f" => "eine", "n" => "ein" },
    [ "neg", nil ] => { "m" => "kein", "f" => "keine", "n" => "kein" },
    [ "poss", "mein" ] => { "m" => "mein", "f" => "meine", "n" => "mein" },
    [ "poss", "euer" ] => { "m" => "euer", "f" => "eure", "n" => "euer" },
    [ "poss", "Ihr" ] => { "m" => "Ihr", "f" => "Ihre", "n" => "Ihr" },
    [ "dem", "dieser" ] => { "m" => "diese", "f" => "diese", "n" => "diese" },
    [ "dem", "jeder" ] => { "m" => "jede", "f" => "jede", "n" => "jede" },
    [ "dem", "welcher" ] => { "m" => "welche", "f" => "welche", "n" => "welche" }
  }.freeze

  test "determiner chip is the nominative singular of the noun gender for every gender, case, number and determiner type" do
    CHIPS.each do |(det, lemma), by_gender|
      NOUNS.each do |gender, noun|
        %w[nom akk dat gen].each do |kase|
          %w[sg pl].each do |number|
            next if number == "pl" && (det == "indef" || lemma == "jeder")

            r = inflector.inflect(np(kase, number, noun, det: det, det_lemma: lemma))
            want = number == "pl" && %w[neg poss].include?(det) ? (lemma || "kein") : by_gender.fetch(gender)
            assert_equal [ want, noun ], r.chips, "#{det} #{lemma} #{kase} #{number} #{noun}"
          end
        end
      end
    end
  end

  test "reported item: hinter ___ Lampe shows die, Lampe; Mann and Kind keep der / das; plural of Lampe still die" do
    assert_equal %w[die Lampe], inflector.inflect(np("akk", "sg", "Lampe")).chips
    assert_equal %w[die Lampe], inflector.inflect(np("dat", "sg", "Lampe")).chips
    assert_equal %w[der Mann], inflector.inflect(np("dat", "sg", "Mann")).chips
    assert_equal %w[das Kind], inflector.inflect(np("gen", "sg", "Kind")).chips
    assert_equal %w[die Lampe], inflector.inflect(np("dat", "pl", "Lampe")).chips
    assert_equal %w[die Lampe], inflector.inflect(np("nom", "pl", "Lampe")).chips
  end

  test "zero article gives no determiner chip, adjectives and nouns stay bare lemmas" do
    assert_equal %w[neu Kollege], inflector.inflect(np("nom", "pl", "Kollege", det: "none", adj: [ "neu" ])).chips
    assert_equal %w[die klein Lampe], inflector.inflect(np("dat", "sg", "Lampe", adj: [ "klein" ])).chips
  end

  test "the answer, token lemmas and the token info used by the checker are unchanged" do
    r = inflector.inflect(np("dat", "sg", "Lampe", adj: [ "klein" ]))
    assert_equal [ "der kleinen Lampe" ], r.variants
    assert_equal %w[der klein Lampe], r.tokens.map(&:lemma)
    assert_equal "der", r.token_info.first["lemma"]
  end

  test "pronoun chips: relative and demonstrative take the nominative of the referent gender, personal and reflexive are unchanged" do
    { "m" => "der", "f" => "die", "n" => "das", "pl" => "die" }.each do |gn, chip|
      %w[relative demonstrative].each do |type|
        r = inflector.inflect({ "type" => "pron", "pron_type" => type, "gn" => gn, "case" => "dat" })
        assert_equal [ chip ], r.chips, "#{type} #{gn}"
      end
    end
    assert_equal [ "meine" ], inflector.inflect({ "type" => "pron", "pron_type" => "possessive", "lemma" => "mein", "gn" => "f", "case" => "dat" }).chips
    assert_equal [ "ich" ], inflector.inflect({ "type" => "pron", "pron_type" => "personal", "person" => "1sg", "case" => "akk" }).chips
    assert_equal [ "er" ], inflector.inflect({ "type" => "pron", "pron_type" => "reflexive", "person" => "3sg_m", "case" => "dat" }).chips
  end

  PERSON_NOM = { "1sg" => "ich", "2sg" => "du", "3sg_m" => "er", "3sg_f" => "sie", "3sg_n" => "es", "1pl" => "wir", "2pl" => "ihr", "3pl" => "sie", "formal" => "Sie" }.freeze
  FORBIDDEN_CHIPS = %w[sich mich dich mir dir ihn ihm ihnen Ihnen uns euch].freeze

  test "A-38: reflexive chip is the nominative personal pronoun of the person, for every person and case, never sich" do
    PERSON_NOM.each do |person, nom|
      %w[akk dat].each do |kase|
        r = inflector.inflect({ "type" => "pron", "pron_type" => "reflexive", "person" => person, "case" => kase })
        assert_equal [ nom ], r.chips, "reflexive #{person} #{kase}"
        assert_not_includes FORBIDDEN_CHIPS, r.chips.first
        assert_equal "sich", r.tokens.first.lemma, "the engine lemma of the reflexive stays sich"
      end
    end
    assert_equal [ "mich" ], inflector.inflect({ "type" => "pron", "pron_type" => "reflexive", "person" => "1sg", "case" => "akk" }).variants
  end

  test "A-38: personal pronoun chip is the nominative of the form's own person for every person and case (ihm -> er, ihnen -> sie, Ihnen -> Sie)" do
    PERSON_NOM.each do |person, nom|
      %w[nom akk dat gen].each do |kase|
        r = inflector.inflect({ "type" => "pron", "pron_type" => "personal", "person" => person, "case" => kase })
        assert_equal [ nom ], r.chips, "personal #{person} #{kase}"
      end
    end
    assert_equal [ "er" ], inflector.inflect({ "type" => "pron", "pron_type" => "personal", "person" => "3sg_m", "case" => "dat" }).chips
    assert_equal [ "es" ], inflector.inflect({ "type" => "pron", "pron_type" => "personal", "person" => "3sg_n", "case" => "dat" }).chips
  end

  test "A-38 sweep: every personal and reflexive seed has a nominative-pronoun chip of the answer's person" do
    nom = PERSON_NOM.values.uniq
    pron = registry.seeds.all.select { |s| s.gap["type"] == "pron" && %w[personal reflexive].include?(s.gap["pron_type"]) }
    assert_operator pron.size, :>=, 100
    bad = pron.reject { |s| s.chips == [ PERSON_NOM.fetch(s.gap["person"]) ] && nom.include?(s.chips.first) && inflector.inflect(s.gap).chips == s.chips }
    assert_empty bad.map(&:id)
  end

  test "all seeds: the determiner chip equals the nominative singular of the noun gender and the stored chips are the engine's" do
    bad = []
    registry.seeds.all.each do |s|
      r = inflector.inflect(s.gap)
      bad << "#{s.id}: stored #{s.chips} engine #{r.chips}" if s.chips && s.chips.sort != r.chips.sort
      if s.gap["type"] == "np" && s.gap.dig("det", "type") != "none"
        noun = registry.lexicon.noun(s.gap["noun"])
        det = s.gap["det"]
        want = det["lemma"] == "alle" ? "alle" : inflector.inflect(np("nom", s.gap["number"], noun.lemma, det: det["type"], det_lemma: det["lemma"])).chips.first
        bad << "#{s.id}: det chip #{r.chips.first} != #{want}" unless r.chips.first == want && (s.chips.nil? || s.chips.include?(want))
      elsif s.gap["type"] == "pron" && %w[relative demonstrative].include?(s.gap["pron_type"])
        bad << "#{s.id}: pronoun chip #{s.chips}" unless s.chips == [ { "m" => "der", "f" => "die", "n" => "das", "pl" => "die" }.fetch(s.gap["gn"]) ]
      end
    rescue Grammar::InflectionError => e
      bad << "#{s.id}: #{e.message}"
    end
    assert_empty bad.first(10), "#{bad.size} chip violations"
  end
end
