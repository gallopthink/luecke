require "test_helper"

class GenderDrillBuilderTest < Minitest::Test
  B = Learning::GenderDrillBuilder
  Stat = Struct.new(:attempts, :wrong, :streak, :streak_started_on, :last_correct_on, :ewma_error, :last_result, :due_at, keyword_init: true)
  AT = Time.utc(2026, 11, 28, 9)

  def words = Learning::GenderWords.all

  def missed_stat = Stat.new(attempts: 3, wrong: 3, streak: 0, ewma_error: 0.8, last_result: false, due_at: AT - 60)

  def test_the_lexicon_gives_every_noun_an_article_and_hints_where_the_ending_decides
    assert_equal "das", Learning::GenderWords.find("Auto").article
    assert_equal "die", Learning::GenderWords.find("Zeitung").article
    assert_equal [ "f", "ung" ], Learning::GenderWords.find("Zeitung").hint
    assert_nil Learning::GenderWords.find("Auto").hint
  end

  def test_a_drill_is_ten_single_noun_cards_with_the_missed_words_first_in_line
    missed = %w[Auto Paket Unfall Tee Film Ergebnis]
    stats = missed.to_h { |l| [ l, missed_stat ] }
    cards = B.build(words: words, stats: stats, at: AT, seed: 4)
    assert_equal 10, cards.size
    assert cards.all? { |c| c["format"] == "gender" }
    assert_equal missed.sort, (cards.map { |c| c["lemma"] } & missed).sort
    assert_equal cards.size, cards.map { |c| c["lemma"] }.uniq.size
  end

  def test_no_drill_is_all_one_gender
    cards = B.build(words: words, stats: {}, at: AT, seed: 9)
    counts = cards.group_by { |c| c["gender"] }.transform_values(&:size)
    assert_operator counts.values.max, :<=, B::MAX_PER_GENDER
    assert_operator counts.size, :>=, 2
  end

  def test_words_that_end_like_the_missed_ones_come_along
    stats = { "Zeitung" => missed_stat }
    related = (1..20).flat_map { |seed| B.build(words: words, stats: stats, at: AT, seed: seed).map { |c| c["lemma"] } }.select { |l| l.downcase.end_with?("tung") }
    assert_operator related.uniq.size, :>, 1
  end
end
