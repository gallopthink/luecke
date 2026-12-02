require "test_helper"

# The n-Deklination drill: only choice-of-four cards (one n-Deklination word, three look-alikes); the yes/no card is gone.
class WordDrillBuilderTest < Minitest::Test
  B = Learning::WordDrillBuilder
  Stat = Struct.new(:attempts, :wrong, :streak, :streak_started_on, :last_correct_on, :ewma_error, :last_result, :due_at, keyword_init: true)
  AT = Time.utc(2026, 11, 28, 9)

  def words = Learning::NDeclWords.all

  def seen_stat(error: 0.3)
    Stat.new(attempts: 2, wrong: 0, streak: 1, streak_started_on: AT.to_date, last_correct_on: AT.to_date, ewma_error: error, last_result: true, due_at: AT - 60)
  end

  def test_every_card_is_a_choice_of_four_with_exactly_one_n_deklination_word
    cards = B.build(words: words, stats: {}, at: AT, seed: 1)
    assert_includes 8..B::SIZE, cards.size
    cards.each do |c|
      assert_equal "pick4", c["format"]
      assert_equal 4, c["options"].size
      assert_equal [ c["target"] ], c["options"].select { |o| o["n_decl"] }.map { |o| o["lemma"] }
    end
    all = cards.flat_map { |c| c["options"].map { |o| o["lemma"] } }
    assert_equal all.size, all.uniq.size, "no word twice in one drill"
  end

  def test_a_word_the_learner_keeps_missing_comes_back_as_a_target
    stats = words.to_h { |w| [ w.lemma, seen_stat(error: 0.1) ] }
    stats["Student"] = seen_stat(error: 0.9).tap { |s| s.last_result = false }
    20.times { |seed| assert_includes B.build(words: words, stats: stats, at: AT, seed: seed).map { |c| c["target"] }, "Student" }
  end

  def test_a_look_alike_taken_for_n_deklination_before_comes_back_as_a_distractor
    stats = { "Chef" => seen_stat(error: 0.9).tap { |s| s.last_result = false } }
    skip "Chef is not in the word bank" unless words.any? { |w| w.lemma == "Chef" && !w.n_decl }
    cards = B.build(words: words, stats: stats, at: AT, seed: 4)
    assert_includes cards.flat_map { |c| c["options"].map { |o| o["lemma"] } }, "Chef"
  end

  def test_the_retry_card_has_the_same_target_and_other_look_alikes
    c = B.card_for("Student", rng: Random.new(3))
    assert_equal "pick4", c["format"]
    assert_equal "Student", c["target"]
    assert_nil B.card_for("Tisch")
  end
end
