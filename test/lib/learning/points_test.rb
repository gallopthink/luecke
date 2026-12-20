require "test_helper"

class Learning::PointsTest < ActiveSupport::TestCase
  Pts = Learning::Points

  test "band points are strictly increasing with difficulty and never negative (AC-48)" do
    assert_equal({ "A1" => 1, "A2" => 1, "B1" => 2, "B2" => 2, "C1" => 3 }, %w[A1 A2 B1 B2 C1].index_with { |c| Pts.band(c) })
    assert_equal [ 1, 2, 3 ], (1..3).map { |b| Pts.for(correct: true, band: b) }
    assert_equal [ 0, 0, 0 ], (1..3).map { |b| Pts.for(correct: false, band: b) }
  end

  test "cefr_band keyword is accepted as an alias" do
    assert_equal 2, Pts.for(correct: true, cefr_band: 2)
    assert_raises(ArgumentError) { Pts.for(correct: true) }
  end

  test "eszett bonus applies to correct answers only (AC-75)" do
    assert_equal 2, Pts.for(correct: true, band: 2, eszett_typed: true), "no bonus by default (owner, 2026-12-20)"
    assert_equal 0, Pts.for(correct: false, band: 2, eszett_typed: true)
    assert_equal 5, Pts.for(correct: true, band: 2, eszett_typed: true, eszett_bonus: 3)
  end

  test "breakdown has the API shape" do
    assert_equal({ base: 2, bonus: 1, awarded: 3, reason: "eszett_typed" }, Pts.breakdown(correct: true, band: 2, eszett_typed: true, eszett_bonus: 1))
    assert_equal({ base: 2, bonus: 0, awarded: 2, reason: nil }, Pts.breakdown(correct: true, band: 2))
    assert_equal({ base: 0, bonus: 0, awarded: 0, reason: nil }, Pts.breakdown(correct: false, band: 2, eszett_typed: true))
  end

  test "eszett_typed? is true only when the expected answer has an eszett and the learner typed it" do
    assert Pts.eszett_typed?(typed: "die großen Straßen", expected: "die großen Straßen")
    refute Pts.eszett_typed?(typed: "die grossen Strassen", expected: "die großen Straßen")
    refute Pts.eszett_typed?(typed: "die großen Strassen", expected: "die großen Straßen") # every eszett token must be typed
    refute Pts.eszett_typed?(typed: "schoenen Maeusen", expected: "schönen Mäusen")       # ae/oe/ue: no bonus
    refute Pts.eszett_typed?(typed: "daß", expected: "dass")                              # no eszett expected
    refute Pts.eszett_typed?(typed: "", expected: nil)
  end

  LEVELS = { "ART.AKK.M.EIN" => "A1", "ADJ.AKK.M.WEAK" => "A2", "NOUN.NDECL.AKK" => "B1", "PRON.REL.GEN.PL" => "B2",
             "ART.NOM.PL.DEF" => "A1", "NOUN.PL.S" => "A1", "NOUN.PL.UMLAUT_E" => "A2" }.freeze
  CEFR = ->(code) { LEVELS[code] }

  test "points per grammar decision, weighted by its level: agreement all or nothing, noun forms each on their own" do
    pts = Learning::Points
    nachbarn = [ { rc_code: "ART.AKK.M.EIN", correct: true }, { rc_code: "ADJ.AKK.M.WEAK", correct: true }, { rc_code: "NOUN.NDECL.AKK", correct: true } ]
    assert_equal 6, pts.for_skills(outcomes: nachbarn, band: 1, cefr_of: CEFR), "meinen freundlichen Nachbarn: 1 + 2 + 3"
    assert_equal 3, pts.for_skills(outcomes: [ nachbarn[0].merge(correct: false), nachbarn[1], nachbarn[2] ], band: 1, cefr_of: CEFR),
                 "a wrong ending zeroes all endings; the n-Deklination still counts"
    assert_equal 4, pts.for_skills(outcomes: [ { rc_code: "PRON.REL.GEN.PL", correct: true } ], band: 2, cefr_of: CEFR), "deren (B2) is worth more ..."
    assert_equal 2, pts.for_skills(outcomes: [ { rc_code: "ART.NOM.PL.DEF", correct: true }, { rc_code: "NOUN.PL.S", correct: true } ], band: 1, cefr_of: CEFR),
                 "... than die Fans (two A1 decisions)"
    assert_equal 6, pts.max_for(rc_codes: nachbarn.map { |o| o[:rc_code] }, band: 1, cefr_of: CEFR)
    assert_equal 3, pts.for_skills(outcomes: [ { rc_code: "UNKNOWN.X", correct: true } ], band: 3), "unknown level: the exercise band"
    b = pts.breakdown(correct: false, band: 1, cefr_of: CEFR, outcomes: [ { rc_code: "ART.NOM.PL.DEF", correct: false }, { rc_code: "NOUN.PL.UMLAUT_E", correct: true } ])
    assert_equal 2, b[:awarded], "die Gäste with a wrong article: the A2 plural"
  end
end
