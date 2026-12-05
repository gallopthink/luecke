require "test_helper"

class Learning::CaseSlipTest < ActiveSupport::TestCase
  INFO = [ { "role" => "det" }, { "role" => "adj" }, { "role" => "noun" } ].freeze

  def diag(errors, ok)
    { "errors" => errors, "token_diff" => ok.map { |o| { "ok" => o } } }
  end

  test "a wrong article case is a case mistake of the verb / preposition" do
    assert Learning::CaseSlip.case_error?(diag([ { "role" => "det", "kind" => "case" } ], [ false, true, true ]), INFO)
    assert Learning::CaseSlip.case_error?(diag([ { "role" => "det", "kind" => "case_and_gn" } ], [ false, true, true ]), INFO)
  end

  test "plural, gender and ending slips are not ('mit einfachen Wörter', 'diesen Arbeit', 'wegen des schönes Wetters')" do
    refute Learning::CaseSlip.case_error?(diag([ { "role" => "noun", "kind" => "ending" } ], [ true, true, false ]), INFO)
    refute Learning::CaseSlip.case_error?(diag([ { "role" => "det", "kind" => "gn" } ], [ false, true, true ]), INFO)
    refute Learning::CaseSlip.case_error?(diag([ { "role" => "adj", "kind" => "case" } ], [ true, false, true ]), INFO)
  end

  test "an adjective in the wrong case with no right article is a case mistake; no diagnosis counts as one" do
    assert Learning::CaseSlip.case_error?(diag([ { "role" => "adj", "kind" => "case" } ], [ false, false, true ]), [ { "role" => "adj" }, { "role" => "noun" } ])
    assert Learning::CaseSlip.case_error?(nil, INFO)
  end
end
