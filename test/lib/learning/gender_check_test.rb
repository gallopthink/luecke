require "test_helper"

class GenderCheckTest < Minitest::Test
  G = Learning::GenderCheck

  def paradigms = @paradigms ||= Grammar::Paradigms.load

  def token_info(case_:, gn:, det_type: "def", lemma: "der", form: nil)
    [ { "role" => "det", "lemma" => lemma, "form" => form, "facets" => [ { "word_class" => "art", "det_type" => det_type, "case" => case_, "gn" => gn } ] },
      { "role" => "noun", "lemma" => "Auto", "facets" => [] } ]
  end

  def verdict(typed, correct: false, **info) = G.verdict(token_info: token_info(**info), raw_answer: typed, correct: correct, paradigms: paradigms)

  def test_a_right_answer_shows_the_gender_is_known
    assert_equal :ok, verdict("das Auto", correct: true, case_: "akk", gn: "n")
  end

  def test_a_right_article_shared_with_another_gender_proves_nothing
    assert_nil verdict("dem Auto", correct: true, case_: "dat", gn: "n")    # dem is masculine too
    assert_nil verdict("ein Auto", correct: true, case_: "nom", gn: "n", det_type: "indef", lemma: "ein") # ein is masculine too
    assert_equal :ok, verdict("der Tisch", correct: true, case_: "nom", gn: "m")
  end

  def test_the_article_of_another_gender_is_a_gender_mistake
    assert_equal :wrong, verdict("den Auto", case_: "akk", gn: "n")   # den = masculine accusative
    assert_equal :wrong, verdict("die Auto", case_: "nom", gn: "n")   # die = feminine
    assert_equal :wrong, verdict("einen Auto", case_: "akk", gn: "n", det_type: "indef", lemma: "ein")
  end

  def test_other_mistakes_are_no_gender_signal
    assert_nil verdict("dem Auto", case_: "akk", gn: "n")   # dem is a dative form: a case mistake
    assert_nil verdict("dne Auto", case_: "akk", gn: "n")   # typo
    assert_nil verdict("", case_: "akk", gn: "n")
    assert_nil verdict("dem Auto", case_: "dat", gn: "n")   # dem fits masculine and neuter: no way to tell
  end

  def test_a_bare_ein_word_is_a_missing_ending_not_a_gender_mistake
    assert_nil verdict("mein Neffe", case_: "akk", gn: "m", det_type: "poss", lemma: "mein", form: "meinen")
    assert_nil verdict("ein Lampe", case_: "nom", gn: "f", det_type: "indef", lemma: "ein", form: "eine")
    assert_equal :wrong, verdict("einen Auto", case_: "akk", gn: "n", det_type: "indef", lemma: "ein", form: "ein")
    assert_nil verdict("diese Chef", case_: "nom", gn: "m", det_type: "dem", lemma: "dieser", form: "dieser")
  end

  def test_an_article_of_the_right_gender_in_another_case_is_a_case_slip
    assert_nil verdict("der Patient", case_: "gen", gn: "m")
    assert_equal :wrong, verdict("den Rathaus", case_: "akk", gn: "n")
  end

  def test_exercises_without_a_gender_article_are_ignored
    assert_nil G.verdict(token_info: [ { "role" => "noun", "facets" => [] } ], raw_answer: "x", correct: false, paradigms: paradigms)
    assert_nil verdict("die Autos", case_: "nom", gn: "pl")
  end
end
