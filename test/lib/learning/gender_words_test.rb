require "test_helper"

class GenderWordsTest < Minitest::Test
  def test_drill_only_nouns_join_the_gender_words_without_duplicating_lexicon_nouns
    all = Learning::GenderWords.all
    assert_equal "f", all.find { |w| w.lemma == "Schicht" }.gender
    assert_equal "das", all.find { |w| w.lemma == "Feature" }.article
    assert_equal all.size, all.map(&:lemma).uniq.size
    assert_includes Learning::GenderWords.extra_lemmas, "Roadmap"
  end
end
