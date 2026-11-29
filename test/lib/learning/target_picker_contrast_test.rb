require "test_helper"

class TargetPickerContrastTest < ActiveSupport::TestCase
  Item = Struct.new(:rc_code)

  test "after two items of one topic the next target comes from another topic" do
    catalog = Learning::Catalog.from_rows([
      { code: "G1", rule_code: "G", topic: "genitiv", cefr: "A1" }, { code: "G2", rule_code: "G", topic: "genitiv", cefr: "A1" },
      { code: "D1", rule_code: "D", topic: "dativ", cefr: "A1" }
    ])
    state = Struct.new(:catalog, :recent_served).new(catalog, [ Item.new("G1"), Item.new("G2") ])
    session = Struct.new(:items).new([])
    pick = Learning::TargetPicker.contrast_pick(nil, state, session, %w[G1 G2 D1], after: 2)
    assert_equal "D1", pick
    state.recent_served = [ Item.new("G1"), Item.new("D1") ]
    assert_nil Learning::TargetPicker.contrast_pick(nil, state, session, %w[G1 G2 D1], after: 2)
  end
end
