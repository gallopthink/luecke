require "test_helper"

# The timer of the timed quiz checks follows the learner: 4 right in a row -> shorter (about 84 % right), a miss -> longer (owner, 2026-12-13).
class StressClockTest < ActiveSupport::TestCase
  C = Learning::StressClock

  def drill_with(user, results)
    cards = results.map { |r| { "drill_kind" => "gender", "stress" => true, "result" => r, "lemma" => "Tisch" } }
    user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "completed", cards: cards, size: cards.size, kind: "mixed", started_at: Time.current)
  end

  test "starts at the base time, gets shorter with right answers, longer after a miss, never under the floor" do
    user = User.create!(kind: "guest", last_seen_at: Time.current)
    assert_equal 4.0, C.seconds(user)["gender"]
    drill_with(user, [ true, true ])
    assert_equal 4.0, C.seconds(user)["gender"], "two right are not enough any more (owner, 2026-12-19: too tight)"
    drill_with(user, [ true, true ])
    assert_equal 3.6, C.seconds(user)["gender"]
    drill_with(user, [ false ])
    assert_equal 4.7, C.seconds(user)["gender"]
    assert_operator C.reading_floor({ "lemma" => "Brunnen", "options" => %w[Brunnen Brünnen Brunnens Brünne] }), :>=, 6.5
    drill_with(user, [ true ] * 60)
    assert_equal C::FLOOR["gender"], C.seconds(user)["gender"]
  end
end
