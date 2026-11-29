require "test_helper"

class Learning::PlanTest < ActiveSupport::TestCase
  Plan = Learning::Plan

  def build(seed: 1, **opts)
    avail = opts.slice(:drill, :frontier, :review)
    Plan.build(counts_available: avail, rng: Random.new(seed), **opts.except(:drill, :frontier, :review))
  end

  test "default composition is drill x6, frontier x3, review x1 in 10 slots" do
    slots = build(drill: 4, frontier: 9, review: 5)
    assert_equal 10, slots.size
    assert_equal({ "drill" => 6, "frontier" => 3, "review" => 1 }, slots.tally)
  end

  test "placement phase: all slots are placement" do
    assert_equal [ "placement" ] * 10, build(placement: true)
  end

  test "no frontier RC: frontier slots become drill" do
    assert_equal({ "drill" => 9, "review" => 1 }, build(drill: 3, frontier: 0, review: 2).tally)
  end

  test "no mastered RC: the review slot becomes drill" do
    assert_equal({ "drill" => 7, "frontier" => 3 }, build(drill: 3, frontier: 5, review: 0).tally)
  end

  test "no drill RC: drill slots become frontier, then review (at most 2 review)" do
    t = build(drill: 0, frontier: 5, review: 5).tally
    assert_equal 10, t.values.sum
    assert_operator t["review"].to_i, :<=, 2
    assert_operator t["frontier"], :>=, 8
  end

  test "nothing available at all still yields 10 slots (the selector falls back to the whole pool)" do
    assert_equal 10, build(drill: 0, frontier: 0, review: 0).size
  end

  test "at most 2 review slots and at least 1 frontier slot when frontier RCs exist (AC-16)" do
    20.times do |seed|
      t = build(drill: 0, frontier: 4, review: 9, seed: seed).tally
      assert_operator t["review"].to_i, :<=, 2
      assert_operator t["frontier"].to_i, :>=, 1
    end
  end

  test "slot 1 is a drill and the first three slots never start with two non-drill slots in a row" do
    50.times do |seed|
      slots = build(drill: 5, frontier: 5, review: 5, seed: seed)
      assert_equal "drill", slots.first
      refute(slots[1] != "drill" && slots[2] != "drill", "seed #{seed}: #{slots.inspect}")
    end
  end

  test "same seed, same order; different seeds differ somewhere" do
    a = build(drill: 5, frontier: 5, review: 5, seed: 7)
    assert_equal a, build(drill: 5, frontier: 5, review: 5, seed: 7)
    assert_operator (0..10).map { |s| build(drill: 5, frontier: 5, review: 5, seed: s) }.uniq.size, :>, 1
  end

  test "other session sizes keep the 60/30/10 proportions" do
    t = build(drill: 3, frontier: 3, review: 3, size: 5).tally
    assert_equal 5, t.values.sum
    assert_equal 3, t["drill"]
    assert_equal 20, build(drill: 3, frontier: 3, review: 3, size: 20).size
  end

  test "mix over 20 sessions of a learner with weak and mastered RCs is inside the AC-16 bands" do
    totals = Hash.new(0)
    20.times { |s| build(drill: 1, frontier: 9, review: 6, seed: s).each { |k| totals[k] += 1 } }
    assert_includes 100..130, totals["drill"]
    assert_includes 40..70, totals["frontier"]
    assert_includes 10..30, totals["review"]
  end
end
