require "test_helper"

# Burst, then space: a rule-context met for the first time or just missed returns in the same round, a few items later, a limited number of times.
class BurstPickTest < ActiveSupport::TestCase
  Item = Struct.new(:rc_code)
  NOW = Time.utc(2026, 10, 31, 12, 0, 0)
  Est = Struct.new(:level_index) do
    def effective(_code, _now) = 0.3
  end

  def state_for(states)
    catalog = Learning::Catalog.from_rows(%w[P1 A1 A2 A3 A4].map { |c| { code: c, rule_code: c, topic: c, cefr: "A1" } })
    Struct.new(:catalog, :states, :now).new(catalog, states, NOW)
  end

  def seen(consecutive_correct:, n:, minutes_ago: 5)
    Learning::Mastery.initial.with(n: n, consecutive_correct: consecutive_correct, last_seen_at: NOW - minutes_ago * 60)
  end

  def pick(items, states, params = Learning::Params.default.with(burst: { repeats: 2 }))
    Learning::TargetPicker.burst_pick(Est.new(0), state_for(states), Struct.new(:items).new(items.map { |c| Item.new(c) }), params)
  end

  test "a missed rule-context returns after at least min_gap other items" do
    states = { "P1" => seen(consecutive_correct: 0, n: 4) }
    assert_nil pick(%w[P1 A1 A2], states)
    assert_equal "P1", pick(%w[P1 A1 A2 A3], states)
  end

  test "a rule-context met for the first time is repeated too, a secure one is not" do
    assert_equal "P1", pick(%w[P1 A1 A2 A3], { "P1" => seen(consecutive_correct: 1, n: 1) })
    assert_nil pick(%w[P1 A1 A2 A3], { "P1" => seen(consecutive_correct: 3, n: 8) })
  end

  test "at most `repeats` repeats per round, and only while the miss is recent" do
    states = { "P1" => seen(consecutive_correct: 0, n: 4) }
    assert_nil pick(%w[P1 A1 P1 A2 P1 A3 A4 A1], states)
    assert_nil pick(%w[P1 A1 A2 A3], { "P1" => seen(consecutive_correct: 0, n: 4, minutes_ago: 120) })
  end

  test "a miss on one cell of the ein-word rule brings its sibling cells into the same round" do
    codes = %w[ADJ.NOM.M.MIXED ADJ.NOM.N.MIXED ADJ.AKK.N.MIXED A1 A2 A3]
    catalog = Learning::Catalog.from_rows(codes.map { |c| { code: c, rule_code: "ADJ.MIXED", topic: "adj", cefr: "A1" } })
    state = Struct.new(:catalog, :states, :now).new(catalog, { "ADJ.NOM.M.MIXED" => seen(consecutive_correct: 0, n: 30) }, NOW)
    session = Struct.new(:items).new(%w[ADJ.NOM.M.MIXED A1 A2 A3].map { |c| Item.new(c) })
    pick = Learning::TargetPicker.burst_pick(Est.new(0), state, session, Learning::Params.default.with(burst: { repeats: 2 }))
    assert_includes %w[ADJ.NOM.N.MIXED ADJ.AKK.N.MIXED], pick, "a sibling not yet seen this round comes first"
  end

  test "off by default (the strict simulation parameters)" do
    assert_nil pick(%w[P1 A1 A2 A3], { "P1" => seen(consecutive_correct: 0, n: 4) }, Learning::Params.default)
  end
end

class AnyFallbackOrderTest < ActiveSupport::TestCase
  Est = Struct.new(:level_index) do
    def effective(code, _now) = code == "SECURE" ? 0.95 : 0.4
  end

  test "the last-resort fallback puts not-yet-secure rule-contexts before secure ones, even when the secure one was seen longest ago" do
    catalog = Learning::Catalog.from_rows(%w[SECURE WEAK].map { |c| { code: c, rule_code: c, topic: c, cefr: "A1" } })
    old = Learning::Mastery.initial.with(last_seen_at: Time.utc(2026, 1, 1))
    recent = Learning::Mastery.initial.with(last_seen_at: Time.utc(2026, 10, 31))
    state = Struct.new(:catalog, :states, :now).new(catalog, { "SECURE" => old, "WEAK" => recent }, Time.utc(2026, 11, 1))
    assert_equal %w[WEAK SECURE], Learning::TargetPicker.any(Est.new(0), state, Learning::Params.default).first(2)
  end
end
