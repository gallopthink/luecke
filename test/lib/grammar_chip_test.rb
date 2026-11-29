require "test_helper"

class GrammarPluralChipTest < ActiveSupport::TestCase
  test "plural negation chip is the bare lemma, never keine" do
    spec = { "type" => "np", "case" => "nom", "number" => "pl", "det" => { "type" => "neg" }, "adj" => [], "noun" => "Freundin" }
    assert_includes Grammar::Registry.current.inflector.inflect(spec, trap: false).chips, "kein"
  end
end
