require "test_helper"

class WordDrillBuilderTest < Minitest::Test
  B = Learning::WordDrillBuilder
  Stat = Struct.new(:attempts, :wrong, :streak, :streak_started_on, :last_correct_on, :ewma_error, :last_result, :due_at, keyword_init: true)
  AT = Time.utc(2026, 11, 28, 9)

  def words = Learning::NDeclWords.all

  def seen_stat(error: 0.3)
    Stat.new(attempts: 2, wrong: 0, streak: 1, streak_started_on: AT.to_date, last_correct_on: AT.to_date, ewma_error: error, last_result: true, due_at: AT - 60)
  end

  def lemmas(cards) = cards.flat_map { |c| c["format"] == "yn" ? [ c["lemma"] ] : c["options"].map { |o| o["lemma"] } }

  def test_the_first_drill_is_ten_plain_yes_no_cards_with_both_answers_in_play
    cards = B.build(words: words, stats: {}, at: AT, seed: 1, drills_done: 0)
    assert_equal 10, cards.size
    assert cards.all? { |c| c["format"] == "yn" }
    yes = cards.count { |c| c["n_decl"] }
    assert_includes 4..6, yes
    assert_equal cards.size, lemmas(cards).uniq.size
  end

  def test_the_choice_of_four_comes_with_progress_and_has_one_right_word
    stats = words.first(30).to_h { |w| [ w.lemma, seen_stat ] }
    early = B.build(words: words, stats: stats, at: AT, seed: 2, drills_done: 1)
    late = B.build(words: words, stats: stats, at: AT, seed: 2, drills_done: 9)
    pick = ->(cards) { cards.count { |c| c["format"] == "pick4" } }
    assert_operator pick.call(late), :>, pick.call(early)
    late.select { |c| c["format"] == "pick4" }.each do |c|
      assert_equal 4, c["options"].size
      assert_equal [ c["target"] ], c["options"].select { |o| o["n_decl"] }.map { |o| o["lemma"] }
    end
  end

  def test_never_seen_words_are_capped_once_enough_seen_words_exist
    stats = words.first(40).to_h { |w| [ w.lemma, seen_stat ] }
    cards = B.build(words: words, stats: stats, at: AT, seed: 3, drills_done: 3)
    assert_operator cards.count { |c| c["format"] == "yn" && c["new"] }, :<=, B::MAX_NEW
  end

  def test_a_word_the_learner_keeps_missing_comes_back
    stats = words.to_h { |w| [ w.lemma, seen_stat(error: 0.1) ] }
    stats["Student"] = seen_stat(error: 0.9).tap { |s| s.last_result = false }
    20.times do |seed|
      assert_includes lemmas(B.build(words: words, stats: stats, at: AT, seed: seed, drills_done: 0)), "Student"
    end
  end

  def test_the_first_card_is_never_a_choice_of_four
    stats = words.first(30).to_h { |w| [ w.lemma, seen_stat ] }
    10.times { |seed| assert_equal "yn", B.build(words: words, stats: stats, at: AT, seed: seed, drills_done: 6).first["format"] }
  end
end
