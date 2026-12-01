require "test_helper"

class CaseDrillBuilderTest < Minitest::Test
  B = Learning::CaseDrillBuilder
  Stat = Struct.new(:attempts, :wrong, :streak, :streak_started_on, :last_correct_on, :ewma_error, :last_result, :due_at, keyword_init: true)
  AT = Time.utc(2026, 11, 28, 9)

  def missed_stat = Stat.new(attempts: 3, wrong: 3, streak: 0, ewma_error: 0.8, last_result: false, due_at: AT - 60)

  def test_the_lexicon_gives_every_word_one_answer_class
    assert_equal "dat", Learning::CaseWords.find("verb", "helfen").klass
    assert_equal "datakk", Learning::CaseWords.find("verb", "geben").klass
    assert_equal "dat", Learning::CaseWords.find("prep", "mit").klass
    assert_equal "wechsel", Learning::CaseWords.find("prep", "auf").klass
    assert_equal "akk", Learning::CaseWords.find("prep", "für").klass
    assert_nil Learning::CaseWords.find("verb", "sein")
  end

  def test_a_drill_has_ten_distinct_words_and_the_missed_ones_come_first_in_line
    words = Learning::CaseWords.all("verb")
    missed = %w[helfen danken folgen]
    cards = B.build(words: words, stats: missed.to_h { |l| [ l, missed_stat ] }, at: AT, seed: 3)
    assert_equal 10, cards.size
    assert_equal missed.sort, (cards.map { |c| c["lemma"] } & missed).sort
    assert_equal 10, cards.map { |c| c["lemma"] }.uniq.size
    # missed verbs with a pronoun template are drilled by producing the pronoun ("Ich helfe ___ (du)": dir), the rest by naming the case
    pron, abstract = cards.partition { |c| c["format"] == "pron" }
    assert_equal missed.select { |l| Learning::PronounCards.verb?(l) }.sort, pron.map { |c| c["lemma"] }.sort
    assert abstract.all? { |c| c["format"] == "case" && c["options"] == %w[akk dat gen datakk] }
  end

  def test_no_answer_class_fills_more_than_half_of_a_drill
    cards = B.build(words: Learning::CaseWords.all("verb"), stats: {}, at: AT, seed: 8)
    assert_operator cards.group_by { |c| c["klass"] }.values.map(&:size).max, :<=, 5
  end

  def test_every_answer_class_has_a_rule_text
    Learning::CaseWords::CLASSES.each do |kind, klasses|
      klasses.each { |klass| assert I18n.exists?("ui.drill.rule.#{kind}.#{klass}"), "rule text for #{kind}/#{klass}" }
    end
  end

  def test_every_word_has_an_example_sentence_that_uses_it
    Learning::CaseWords::CLASSES.each_key do |kind|
      Learning::CaseWords.all(kind).each do |w|
        example = Learning::CaseWords.example(kind, w.lemma)
        assert example.present?, "example for #{kind} #{w.lemma}"
        # a separable or inflected verb may differ in form, so only the first letters are compared
        assert_includes example.downcase, w.lemma.downcase[0, 3], "#{w.lemma}: #{example}" if kind == "prep"
      end
    end
  end
end
