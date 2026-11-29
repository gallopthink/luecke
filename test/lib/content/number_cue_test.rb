require "test_helper"

# data/grammar/number_test_cases.yaml is THE shared fixture (docs/data-formats.md section 10.2): no hand-written
# duplicate cases here beyond structural checks.
class ContentNumberCueTest < Minitest::Test
  include GrammarSupport

  FIXTURE = Grammar::Data.load("number_test_cases")["cases"]

  def cue = Content::NumberCue.new(registry)

  def test_fixture_is_not_empty
    assert_operator FIXTURE.size, :>=, 30
  end

  def test_every_fixture_row_admitted_and_valid
    failures = []
    FIXTURE.each do |row|
      sentence = row["sentence"]
      kase = row["case"]
      gender = row["gender"]
      admitted = cue.admits(sentence, case: kase, gender: gender)
      failures << "#{sentence.inspect}: admitted #{admitted.to_a.sort} != #{row['admitted'].sort}" unless admitted == row["admitted"].to_set
      res = cue.check(sentence, case: kase, number: row["number"], gender: gender)
      failures << "#{sentence.inspect}: valid=#{res.ok?} != #{row['valid']} (#{res.errors})" unless res.ok? == row["valid"]
    end
    assert_empty failures
  end

  def test_class_level_api_uses_the_registry
    assert_equal Set["pl"], Content::NumberCue.admits("Wir haben zwei ___ eingeladen.", case: "akk", gender: "pl")
    assert_equal Set["sg", "pl"], Content::NumberCue.admits("Wir brauchen ___ .", case: "akk")
    assert_same Content::NumberCue, Grammar::NumberCue
  end

  def test_kein_is_never_a_cue
    assert_equal Set["sg", "pl"], cue.admits("Wir haben keine ___ eingeladen.", case: "akk")
    assert_equal Set["sg", "pl"], cue.admits("Wir haben kein ___ eingeladen.", case: "akk")
  end

  def test_nominative_uses_the_finite_verb_of_its_own_clause
    assert_equal Set["sg"], cue.admits("Heute beginnt ___ um zehn Uhr.", case: "nom")
    assert_equal Set["pl"], cue.admits("Ich glaube, dass ___ morgen kommen.", case: "nom")
    assert_equal Set["sg", "pl"], cue.admits("Ich glaube, ___ pfeift.", case: "nom"), "pfeift is not listed: no guess"
  end

  def test_accusative_object_does_not_take_the_verb_of_another_noun
    assert_equal Set["sg", "pl"], cue.admits("Der Kunde sieht ___ gerade.", case: "akk")
  end

  def test_competing_antecedent_is_a_problem
    res = cue.check("Der Chef dankt ___ , denn er ist sehr nett.", case: "dat", number: "sg", gender: "m")
    refute res.ok?
    assert(res.problems.any? { |p| p.include?("competing antecedent 'Chef'") })
  end

  def test_empty_sentence_without_gap_raises
    assert_raises(ArgumentError) { cue.admits("Kein Gap hier.", case: "nom") }
  end

  def test_declared_cue_must_be_found
    ok = cue.check("Wir haben zwei ___ eingeladen.", case: "akk", number: "pl", gender: "pl", declared: { "kind" => "numeral", "text" => "zwei", "forces" => "pl" })
    assert ok.ok?
    bad = cue.check("Wir haben zwei ___ eingeladen.", case: "akk", number: "pl", gender: "pl", declared: { "kind" => "numeral", "text" => "drei", "forces" => "pl" })
    refute bad.ok?
    fixed = cue.check("Wir haben zwei ___ eingeladen.", case: "akk", number: "pl", gender: "pl", declared: { "kind" => "fixed" })
    assert fixed.ok?
  end
end
