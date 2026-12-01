require "test_helper"

# A few verbs / prepositions at a time: they come back until learned, then the next ones follow.
class Learning::TriggerFocusTest < ActiveSupport::TestCase
  include LearningFactory

  NOW = Time.utc(2026, 10, 28, 12, 0, 0)

  def params = Learning::Params.default.with(trigger: { slots: 4 })

  def stat(n:, recent:, days_ago: 1) = { n: n, correct: recent.count(true), last_at: NOW - days_ago * 86_400, recent: recent }

  def counts = %w[verb:helfen verb:danken verb:gehören prep:mit prep:bei prep:nach verb:sein].to_h { |k| [ k, 8 ] }

  def focus(stats = {}, **over) = Learning::TriggerFocus.call(stats: stats, counts: counts.merge(over), now: NOW, params: params, seed: "u1")

  test "off when no slots are configured" do
    assert_empty Learning::TriggerFocus.call(stats: {}, counts: counts, now: NOW, params: Learning::Params.default, seed: "u1")
  end

  test "a new learner gets three new triggers, never the always-nominative ones" do
    f = focus
    assert_equal 3, f.size
    refute_includes f, "verb:sein"
    assert_equal f, focus, "deterministic for the same learner"
  end

  test "triggers in progress stay in focus before anything new is added" do
    f = focus({ "verb:helfen" => stat(n: 2, recent: [ true, false ]), "prep:mit" => stat(n: 1, recent: [ false ], days_ago: 3) })
    assert_equal %w[verb:helfen prep:mit], f.first(2)
    assert_equal 3, f.size
  end

  test "free places go to the weakest words, words in work stay first" do
    stats = { "verb:helfen" => stat(n: 8, recent: [ false, false, true ] + [ false ] * 5, days_ago: 10),
              "verb:danken" => stat(n: 8, recent: [ true, true, false ] + [ true ] * 5, days_ago: 9),
              "prep:mit" => stat(n: 2, recent: [ true, false ], days_ago: 0.5) }
    assert_equal %w[prep:mit verb:helfen verb:danken], focus(stats).first(3)
  end

  test "a learned trigger leaves the focus and the next one comes in" do
    learned = stat(n: 5, recent: [ true, true, true, false, true ])
    f = focus({ "verb:helfen" => learned })
    refute_includes f, "verb:helfen"
    assert_equal 3, f.size
  end

  test "learned needs enough attempts and a streak at the end" do
    refute Learning::TriggerFocus.learned?(stat(n: 3, recent: [ true, true, true ]), params)
    refute Learning::TriggerFocus.learned?(stat(n: 6, recent: [ true, true, false, true, true, true ]), params)
    assert Learning::TriggerFocus.learned?(stat(n: 4, recent: [ true, true, true, false ]), params)
  end

  test "a trigger that never sits steps aside after give_up_attempts" do
    f = focus({ "verb:helfen" => stat(n: 12, recent: [ false, true, false, false ]) })
    refute_includes f, "verb:helfen"
  end

  test "a learned trigger comes back once after the refresh period" do
    f = focus({ "verb:helfen" => stat(n: 5, recent: [ true, true, true, true, true ], days_ago: 20) })
    assert_includes f, "verb:helfen"
    assert_equal 1, f.count { |k| k == "verb:helfen" }
  end

  test "triggers with too few exercises are not offered" do
    f = focus({}, "verb:helfen" => 2, "verb:danken" => 2, "verb:gehören" => 2)
    refute_includes f, "verb:helfen"
  end

  test "constructions are not triggers" do
    refute Learning::TriggerFocus.trigger?("construction:subjekt")
    assert Learning::TriggerFocus.trigger?("prep:mit")
  end

  test "a missed focus word brings its contrast partner (other case) into the focus" do
    busy = { "verb:helfen" => stat(n: 2, recent: [ true, true ], days_ago: 0.5), "verb:danken" => stat(n: 2, recent: [ true, true ], days_ago: 0.5) }
    f = focus(busy.merge("prep:mit" => stat(n: 2, recent: [ false, true ], days_ago: 0.5)), "prep:ohne" => 8)
    assert_includes f, "prep:ohne", "mit (Dativ) is practised next to ohne (Akkusativ)"
    assert_equal 4, f.size
  end

  test "no partner without a recent miss or without enough sentences" do
    busy = { "verb:helfen" => stat(n: 2, recent: [ true, true ], days_ago: 0.5), "verb:danken" => stat(n: 2, recent: [ true, true ], days_ago: 0.5) }
    refute_includes focus(busy.merge("prep:mit" => stat(n: 2, recent: [ true, true ], days_ago: 0.5)), "prep:ohne" => 8), "prep:ohne"
    refute_includes focus(busy.merge("prep:mit" => stat(n: 2, recent: [ false ], days_ago: 0.5)), "prep:ohne" => 1), "prep:ohne"
  end
end
