require "test_helper"

# Choosing the preposition (Präpositionen): the gap is preposition + phrase; a wrong preposition is a preposition error, a wrong article after
# the right preposition is a case error, and contractions (am, im, zum) carry the article.
class PrepChoiceTest < ActiveSupport::TestCase
  include ContentSupport

  setup { load_seed_subset!(take: 0, extra: %w[praep.002 praep.097 praep.121 praep.137]) }

  def exercise(seed_id) = Exercise.find_by!(source_ref: seed_id)

  def outcomes(seed_id, typed)
    g = Learning::ContentGrader.new.grade(exercise: exercise(seed_id), typed: typed)
    [ g.verdict.to_s, g.outcomes.to_h { |o| [ o.rc_code, o.correct ] } ]
  end

  test "the preposition has no chip; the phrase keeps its chips" do
    e = exercise("praep.097") # Ich warte schon zwanzig Minuten ___. -> auf den Bus
    assert_equal [ "auf den Bus" ], e.answers
    assert_equal %w[der Bus], e.chips
  end

  test "a wrong preposition fails the preposition rule, not the article" do
    verdict, by_rc = outcomes("praep.097", "für den Bus")
    assert_equal "incorrect", verdict
    assert_equal false, by_rc["PREP.VERB.AKK"]
    assert_equal true, by_rc["ART.AKK.M.DEF"]
  end

  test "a wrong article after the right preposition is a case error" do
    verdict, by_rc = outcomes("praep.097", "auf dem Bus")
    assert_equal "incorrect", verdict
    assert_equal true, by_rc["PREP.VERB.AKK"]
    assert_equal false, by_rc["ART.AKK.M.DEF"]
  end

  test "a contraction is the answer; a right answer passes every rule" do
    e = exercise("praep.002") # beim Arzt
    assert_equal [ "beim Arzt" ], e.answers
    verdict, by_rc = outcomes("praep.002", "beim Arzt")
    assert_includes %w[correct correct_typo], verdict
    assert by_rc.values.all?
    verdict, by_rc = outcomes("praep.002", "zum Arzt")
    assert_equal "incorrect", verdict
    assert_equal false, by_rc["PREP.ORT.WO"]
  end

  test "da-words: the whole gap is the word" do
    e = exercise("praep.137")
    assert_equal 1, e.answers.first.split.size
    verdict, = outcomes("praep.137", "dafür")
    assert_equal "incorrect", verdict unless e.answers.include?("dafür")
  end
end
