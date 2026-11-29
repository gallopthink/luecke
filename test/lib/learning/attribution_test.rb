require "test_helper"

class Learning::AttributionTest < ActiveSupport::TestCase
  A = Learning::Attribution
  RC_SLOTS = { "ART.DAT.M.DEF" => [ 0 ], "ADJ.DAT.M.WEAK" => [ 1 ], "NOUN.DAT.PL.N" => [ 2 ] }.freeze

  def outcomes(**opts) = A.outcomes(rc_slots: RC_SLOTS, **opts).to_h { |o| [ o.rc_code, [ o.correct, o.weight ] ] }

  test "correct, typo and transliterated count as correct for every RC" do
    %w[correct correct_typo correct_transliterated].each do |v|
      assert outcomes(verdict: v).values.all? { |ok, w| ok && w == 1.0 }, v
    end
  end

  test "a wrong token is blamed only on the RC covering that slot" do
    slots = [ { slot: 0, correct: true }, { slot: 1, correct: false }, { slot: 2, correct: true } ]
    assert_equal({ "ART.DAT.M.DEF" => [ true, 1.0 ], "ADJ.DAT.M.WEAK" => [ false, 1.0 ], "NOUN.DAT.PL.N" => [ true, 1.0 ] },
                 outcomes(verdict: "incorrect", slot_outcomes: slots))
  end

  test "an RC covering several slots is wrong if any of them is wrong" do
    got = A.outcomes(verdict: "incorrect", rc_slots: { "X" => [ 0, 1 ] }, slot_outcomes: [ { slot: 0, correct: true }, { slot: 1, correct: false } ])
    assert_equal [ false ], got.map(&:correct)
  end

  test "order or word-count errors cannot be attributed: every RC wrong with weight 0.5" do
    got = outcomes(verdict: "incorrect", unattributable: true)
    assert got.values.all? { |ok, w| !ok && w == 0.5 }
  end

  test "an incorrect verdict without slot information is unattributable too" do
    assert outcomes(verdict: "incorrect").values.all? { |ok, w| !ok && w == 0.5 }
  end

  test "an RC without slot information is blamed when anything is wrong" do
    got = A.outcomes(verdict: "incorrect", rc_slots: { "X" => [], "Y" => [ 1 ] }, slot_outcomes: [ { slot: 0, correct: false }, { slot: 1, correct: true } ])
    assert_equal [ false, true ], got.map(&:correct)
  end
end
