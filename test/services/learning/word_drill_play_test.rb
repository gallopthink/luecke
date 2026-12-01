require "test_helper"
require "minitest/mock"

class WordDrillPlayTest < Minitest::Test
  P = Learning::WordDrillPlay

  def test_yes_no_is_graded_against_the_word
    card = { "format" => "yn", "lemma" => "Kunde", "n_decl" => true }
    assert_equal [ true, { "Kunde" => true } ], P.grade(card, "yes")
    assert_equal [ false, { "Kunde" => false } ], P.grade(card, "no")
    assert_nil P.grade(card, "maybe")
  end

  def test_a_wrong_pick_marks_the_look_alike_as_missed_too
    card = { "format" => "pick4", "target" => "Kunde", "options" => [ { "lemma" => "Kunde" }, { "lemma" => "Chef" } ] }
    assert_equal [ true, { "Kunde" => true } ], P.grade(card, "Kunde")
    assert_equal [ false, { "Kunde" => false, "Chef" => false } ], P.grade(card, "Chef")
    assert_nil P.grade(card, "Tisch")
  end

  def test_a_case_card_is_graded_against_its_answer_class
    card = { "format" => "case", "lemma" => "helfen", "klass" => "dat", "options" => %w[akk dat gen datakk] }
    assert_equal [ true, { "helfen" => true } ], P.grade(card, "dat")
    assert_equal [ false, { "helfen" => false } ], P.grade(card, "akk")
    assert_nil P.grade(card, "wechsel")
  end

  def test_a_pronoun_card_is_graded_against_the_form
    card = Learning::PronounCards.card_for("helfen", rng: Random.new(3))
    wrong = (card["options"] - [ card["form"] ]).first
    assert_equal [ true, { "helfen" => true } ], P.grade(card, card["form"])
    assert_equal [ false, { "helfen" => false } ], P.grade(card, wrong)
    assert_nil P.grade(card, "mich")
  end

  W = Struct.new(:lemma)
  S = Struct.new(:attempts, :wrong, :streak, :streak_started_on, :last_correct_on, :ewma_error, :due_at, :last_result)

  def test_a_drill_takes_the_recent_words_plus_every_missed_word_and_at_most_two_fillers
    words = %w[Kunde Nachbar Mensch Held Planet Kollege Herr Bär Affe Junge Präsident].map { |l| W.new(l) }
    at = Time.utc(2026, 11, 29, 12)
    stats = { "Nachbar" => S.new(19, 10, 0, nil, nil, 0.5, at, false) }
    chosen = P.prefer_recent(words, %w[Kunde Mensch Held Planet Kollege].to_set, stats, at).map(&:lemma)
    assert_includes chosen, "Nachbar", "a word missed in a sentence is always in the next drill"
    assert_equal 8, chosen.size, "5 recent + 1 missed + 2 fillers"
    assert_equal 2, (chosen - %w[Kunde Mensch Held Planet Kollege Nachbar]).size
  end

  def test_with_too_little_recent_history_the_whole_list_stays
    words = %w[Kunde Mensch Held].map { |l| W.new(l) }
    assert_equal words, P.prefer_recent(words, %w[Kunde].to_set, {}, Time.utc(2026, 11, 29))
  end

  def test_in_a_mixed_drill_every_card_keeps_its_own_kind_and_word_memory
    drill = Struct.new(:kind).new("mixed")
    assert_equal "gender", P.card_kind(drill, { "drill_kind" => "gender" })
    assert_equal "prep", P.card_kind(Struct.new(:kind).new("prep"), {})
    assert_equal "word", P.stats_kind_for("ndecl")
    assert_equal "verb", P.stats_kind_for("verb")
  end

  def test_a_word_met_a_moment_ago_goes_to_the_end_of_the_drill
    at = Time.utc(2026, 11, 29, 21, 43)
    stat = Struct.new(:last_seen_at)
    stats = { "Neffe" => stat.new(at - 60), "Kunde" => stat.new(at - 600), "Planet" => stat.new(at - 3 * 86_400) }
    cards = %w[Neffe Kunde Planet Held].map { |l| { "format" => "yn", "lemma" => l } }
    Learning::WordTracker.stub(:stats_for, ->(_user, kind:) { stats }) do
      assert_equal %w[Planet Held Kunde Neffe], P.fresh_last(cards, nil, at, "ndecl").map { |c| c["lemma"] }
    end
  end
end
