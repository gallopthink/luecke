require "test_helper"

# Word order and prepositions weigh more than endings (owner, 2026-12-16): drill priority, topic balance and the weak/secure bars.
class Learning::ImpactTest < ActiveSupport::TestCase
  Info = Struct.new(:topic)

  test "word order and prepositions outweigh endings" do
    assert_operator Learning::Impact.of("satzbau"), :>, Learning::Impact.of("adjektivendungen")
    assert_operator Learning::Impact.of("praepositionen"), :>, Learning::Impact.of("dativ")
    assert_equal 1.0, Learning::Impact.of("unknown")
  end

  test "a topic with many rule-contexts does not win by numbers" do
    catalog = { "A1" => Info.new("adjektivendungen"), "A2" => Info.new("adjektivendungen"), "A3" => Info.new("adjektivendungen"), "A4" => Info.new("adjektivendungen"), "W1" => Info.new("satzbau") }
    d = Learning::Impact.topic_damping(catalog.keys, catalog)
    assert_in_delta 0.5, d["A1"], 1e-9
    assert_in_delta 1.0, d["W1"], 1e-9
  end

  test "high-impact topics stay in the drill longer" do
    th = Learning::Params.default.thresholds
    catalog = { "W" => Info.new("satzbau"), "A" => Info.new("adjektivendungen"), "D" => Info.new("dativ") }
    assert_operator Learning::Impact.mid_for(th, catalog, "W"), :>, th.mid
    assert_operator Learning::Impact.mid_for(th, catalog, "A"), :<, th.mid
    assert_in_delta th.mid, Learning::Impact.mid_for(th, catalog, "D"), 1e-9
    assert_operator Learning::Impact.mastered_for(th, catalog, "W"), :>, th.mastered
    assert_in_delta th.mastered, Learning::Impact.mastered_for(th, catalog, "A"), 1e-9
    assert_operator Learning::Impact.mid_for(th, catalog, "W"), :<, Learning::Impact.mastered_for(th, catalog, "W")
  end
end
