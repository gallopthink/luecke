require "test_helper"

# A missed card comes back until it is answered right, then once more later in the drill; at most MAX_REASKS extra cards per word.
class Learning::DrillRelearningTest < ActiveSupport::TestCase
  P = Learning::WordDrillPlay

  setup do
    @user = User.create!(kind: "guest", last_seen_at: Time.current)
    verbs = %w[helfen danken einladen besuchen fragen kennen sehen vertrauen]
    cards = verbs.map { |v| Learning::PronounCards.card_for(v, rng: Random.new(1)).merge("drill_kind" => "verb") }
    @drill = @user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: cards, size: cards.size,
                                       kind: "mixed", started_at: Time.current)
  end

  def answer(right)
    card = @drill.cards[@drill.position]
    form = right ? card["form"] : (card["options"] - [ card["form"] ]).first
    P.answer!(@drill, answer: form, card_index: @drill.position)
    @drill.reload
  end

  def helfen_positions = @drill.cards.each_index.select { |i| @drill.cards[i]["lemma"] == "helfen" }

  test "miss -> back after 3 other cards; right then -> one more check after 3 others; right again -> done" do
    answer(false)
    assert_equal [ 0, 4 ], helfen_positions
    3.times { answer(true) }
    answer(true) # the retry, answered right
    assert_equal [ 0, 4, 8 ], helfen_positions, "3 cards later, or at the end when fewer are left"
    assert @drill.cards[8]["check"]
    3.times { answer(true) }
    answer(true) # the check
    assert_equal [ 0, 4, 8 ], helfen_positions, "no more after the check"
    answer(true)
    assert @drill.completed?
  end

  test "a word that keeps being missed stops after MAX_REASKS extra cards" do
    answer(false)
    3.times { answer(true) }
    3.times do
      answer(false) while @drill.cards[@drill.position]&.dig("lemma") == "helfen" && @drill.position < @drill.size
      answer(true) while @drill.cards[@drill.position] && @drill.cards[@drill.position]["lemma"] != "helfen" && @drill.position < @drill.size
    end
    assert_equal 1 + P::MAX_REASKS, helfen_positions.size
  end

  test "a right card on the first try earns its points by difficulty, a retry earns nothing" do
    worth = ->(i) { P.card_points(@drill.cards[i]) }
    first = worth.call(0)
    answer(true)
    assert_equal first, @user.reload.points_total
    assert_equal first, PointsEvent.where(word_drill: @drill).sum(:points)
    assert_equal first, @drill.cards[0]["points"]
    answer(false) # card 1 wrong -> retry later
    earned = first + (2..4).sum { |i| worth.call(i) }
    3.times { answer(true) }
    answer(true)  # the retry of card 1, right: no point
    assert_nil @drill.cards[@drill.position - 1]["points"]
    assert_equal earned, @user.reload.points_total
  end

  test "points by difficulty: 1 for a plain pick, more for two things at once, the clock, a level-3 clause" do
    assert_equal 1, P.card_points({ "format" => "gender" })
    assert_equal 2, P.card_points({ "format" => "adj" })
    assert_equal 2, P.card_points({ "format" => "gender", "stress" => true })
    assert_equal 4, P.card_points({ "format" => "vfinal", "seconds" => 12, "level" => 3 })
  end
end
