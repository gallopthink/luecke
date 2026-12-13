require "test_helper"

class Learning::VerbFinalTest < ActiveSupport::TestCase
  V = Learning::VerbFinal

  test "every sentence of the bank closes with its verbs and comes in three levels" do
    assert_equal [ 1, 2, 3 ], V.items.map { |i| i["level"] }.uniq.sort
    V.items.each do |i|
      if (i["type"] || "end") == "end"
        assert_equal i["verbs"], i["answer"].split.last(i["verbs"].size), i["id"]
      else
        assert i["verbs"].all? { |v| i["answer"].split.include?(v) }, i["id"]
      end
    end
    assert_equal V.items.size, V.items.map { |i| i["id"] }.uniq.size, "ids are unique"
  end

  test "grading: the verb at the end is right, the main-clause order is the verb-end slip" do
    card = V.card(V.item("w1"), {})
    assert_equal [ true, nil ], V.grade(card, "die Nacht kurz war").first(2)
    assert_equal [ true, nil ], V.grade(card, "weil die Nacht kurz war.").first(2), "the conjunction typed again is fine"
    assert_equal [ false, "verb_end" ], V.grade(card, "die Nacht war kurz").first(2)
    two = V.card(V.item("w10"), {})
    assert_equal [ false, "verb_order" ], V.grade(two, "ich heute früh musste aufstehen").first(2)
    assert_equal [ false, "other" ], V.grade(two, "ich früh aufstehen musste").first(2)
  end

  test "typos in the given words do not count, and are named (owner, 2026-12-13: weil er keinem Kaffee maf)" do
    card = V.card(V.item("w5"), {})
    ok, cause, notes = V.grade(card, "weil er keinen Kaffee maf")
    assert ok
    assert_nil cause
    assert_equal [ %w[maf mag] ], notes.map { |n| [ n["given"], n["expected"] ] }
    # keinem for keinen is a wrong ending, not a typo: the card is not right (owner, 2026-12-13)
    ok, cause, notes = V.grade(card, "weil er keinem Kaffee mag")
    refute ok
    assert_equal "form", cause
    assert notes.first["form"]
    ok, cause, notes = V.grade(card, "er keinen Tee mag")
    refute ok
    assert_equal "other", cause
    assert_equal [ { "missing" => "kaffee" }, { "extra" => "tee" } ], notes
  end

  test "no clock at first; a clock once the level comes out right; the next level once it is mastered under the clock" do
    user = User.create!(kind: "guest", last_seen_at: Time.current)
    assert_nil V.cards_for(user, at: Time.current).first["seconds"]
    assert_equal 1, V.cards_for(user, at: Time.current).first["level"]
    4.times { |d| Learning::WordTracker.record!(user, "level:1", true, at: d.days.ago, kind: V::KIND) }
    assert V.cards_for(user, at: Time.current).first["seconds"].to_i.positive?
    10.times { |d| Learning::WordTracker.record!(user, "level:1", true, at: (d + 5).hours.from_now, kind: V::KIND) }
    assert_equal 2, V.cards_for(user, at: Time.current).first["level"]
  end

  test "in the quiz: a typed clause is graded, a timeout is a miss even with the right words" do
    user = User.create!(kind: "guest", last_seen_at: Time.current)
    card = V.card(V.item("w1"), {}).merge("seconds" => 9)
    other = V.card(V.item("w2"), {})
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card, other ], size: 2,
                                     kind: "mixed", started_at: Time.current)
    Learning::WordDrillPlay.answer!(drill, answer: "die Nacht kurz war", card_index: 0, timed_out: true)
    drill.reload
    assert_equal false, drill.cards[0]["result"]
    assert drill.cards[0]["late"]
    assert_equal 1, WordStat.find_by(user: user, kind: "vfinal", lemma: "vf:w1").wrong
    Learning::WordDrillPlay.answer!(drill, answer: "es regnet", card_index: 1)
    assert drill.reload.cards[1]["result"]
  end

  test "the clock follows the learner's own pace: a quick typer gets less time than the default, never below the margin" do
    user = User.create!(kind: "guest", last_seen_at: Time.current)
    item = V.item("w5")
    chars = item["clause"].length + item["answer"].length
    cards = 3.times.map { V.card(item, {}).merge("result" => true, "answer" => item["answer"], "elapsed_ms" => (chars / 6.0 * 1000).round) }
    user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "completed", cards: cards, size: 3, kind: "mixed", started_at: Time.current)
    assert_in_delta 6.0, V.typing_cps(user), 0.2
    st = Struct.new(:attempts, :ewma_error).new(3, 0.1)
    assert_operator V.seconds_for(item, st, 6.0), :<, V.seconds_for(item, st, V::DEFAULT_CPS)
    assert_operator V.seconds_for(item, Struct.new(:attempts, :ewma_error).new(50, 0.1), 6.0), :>=, (chars / 6.0 * V::TIGHTEST).ceil
  end
end
