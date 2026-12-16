require "test_helper"

# The multiple-choice drill holds only what needs practice (missed or due): with two such words it has two cards, no fillers.
class Learning::DrillSizeTest < ActiveSupport::TestCase
  test "two words to review make a two-card drill" do
    user = User.create!(kind: "guest", last_seen_at: Time.current)
    now = Time.current
    lemmas = Learning::GenderWords.all.map(&:lemma) & %w[Tisch Lampe Auto Stuhl Buch Hund]
    a, b = lemmas.first(2)
    WordStat.create!(user_id: user.id, lemma: a, kind: "gender", attempts: 2, wrong: 1, streak: 0, last_result: false, last_seen_at: now - 1.hour, due_at: now - 1.hour)
    WordStat.create!(user_id: user.id, lemma: b, kind: "gender", attempts: 3, wrong: 1, streak: 1, last_result: true, last_seen_at: now - 5.days, due_at: now - 1.day)
    # due, but never got wrong: not drilled (the sentences keep it fresh)
    WordStat.create!(user_id: user.id, lemma: lemmas[2], kind: "gender", attempts: 1, wrong: 0, streak: 1, last_result: true, last_seen_at: now - 5.days, due_at: now - 1.day)
    WordStat.create!(user_id: user.id, lemma: "Haus", kind: "gender", attempts: 3, wrong: 0, streak: 3, last_result: true, last_seen_at: now - 1.day, due_at: now + 3.days)
    drill = Learning::WordDrillPlay.start_mixed(user, reason: :mistakes, at: now)
    words = drill.cards.reject { |c| %w[vfinal prepchoice].include?(c["drill_kind"]) || c["stress"] }
    assert_equal [ a, b ].sort, words.map { |c| c["lemma"] }.sort
    # a word answered right before is asked once more under the clock (owner, 2026-12-13: "test knowledge under stress")
    assert_includes drill.cards.select { |c| c["stress"] }.map { |c| c["lemma"] }, "Haus"
    # the verb-final clauses ride along (Learning::VerbFinal, owner 2026-12-13)
    assert_equal Learning::VerbFinal::PER_DRILL, drill.cards.count { |c| c["drill_kind"] == "vfinal" }
    # and so do the "which preposition?" cards (Learning::PrepChoice, owner 2026-12-16)
    assert_equal Learning::PrepChoice::PER_DRILL, drill.cards.count { |c| c["drill_kind"] == "prepchoice" }
  end

  test "nothing to review: no drill" do
    user = User.create!(kind: "guest", last_seen_at: Time.current)
    assert_nil Learning::WordDrillPlay.start_mixed(user, reason: :review, at: Time.current)
  end
end
