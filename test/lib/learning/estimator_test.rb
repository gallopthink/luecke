require "test_helper"

class Learning::EstimatorTest < ActiveSupport::TestCase
  include LearningFactory

  def estimator(states, level: "A1", catalog: small_catalog) = Learning::Estimator.new(catalog: catalog, states: states, level: level)

  test "level prior: 0.6 at or below the level estimate, 0.4 above, A1 when unknown" do
    e = estimator({}, level: "A2")
    assert_in_delta 0.6, e.prior("A.ONE.1"), 1e-12     # A1 <= A2
    assert_in_delta 0.6, e.prior("B.ONE.1"), 1e-12     # A2 <= A2
    assert_in_delta 0.4, e.prior("C.ONE.1"), 1e-12     # B1 > A2
    assert_in_delta 0.4, estimator({}, level: nil).prior("B.ONE.1"), 1e-12
  end

  test "an unpractised RC is exactly its prior, without decay" do
    e = estimator({}, level: "A1")
    assert_in_delta 0.4, e.effective("C.ONE.2", T0 + 100.days), 1e-12
    assert_equal :new, e.classify("C.ONE.2", T0)
  end

  test "hierarchical back-off: a sparse RC borrows the mean of its siblings once they carry >= 3 pseudo-observations" do
    siblings = { "A.ONE.1" => mastery_state(succ: 9, fail: 1), "A.ONE.2" => mastery_state(succ: 8, fail: 2) } # strong group
    e = estimator(siblings.merge("A.ONE.3" => mastery_state(succ: 1, fail: 0)))
    plain = estimator({ "A.ONE.3" => mastery_state(succ: 1, fail: 0) })
    assert_operator e.prior("A.ONE.3"), :>, 0.75
    assert_in_delta 0.6, plain.prior("A.ONE.3"), 1e-12 # no sibling evidence -> level prior
    assert_operator e.p_hat("A.ONE.3"), :>, plain.p_hat("A.ONE.3")
  end

  test "a weak sibling group drags the prior of a new RC below the level prior" do
    weak = { "A.ONE.1" => mastery_state(succ: 1, fail: 9), "A.ONE.2" => mastery_state(succ: 1, fail: 5) }
    assert_operator estimator(weak).prior("A.ONE.4"), :<, 0.4
  end

  test "evidence of other groups is not borrowed" do
    other = { "B.ONE.1" => mastery_state(succ: 20, fail: 0), "B.ONE.2" => mastery_state(succ: 20, fail: 0) }
    assert_in_delta 0.6, estimator(other).prior("A.ONE.1"), 1e-12
  end

  test "the RC's own evidence is not counted twice in its prior" do
    own = { "A.ONE.1" => mastery_state(succ: 30, fail: 0) }
    assert_in_delta 0.6, estimator(own).prior("A.ONE.1"), 1e-12
  end

  test "two attempts on a sparse RC give a sensible estimate between prior and evidence" do
    s = { "C.ONE.1" => mastery_state(succ: 2, fail: 0) }
    e = estimator(s, level: "B1")
    assert_in_delta (2 + (2 * 0.6)) / 4.0, e.p_hat("C.ONE.1"), 1e-12
  end

  test "effective applies the forgetting curve" do
    s = { "A.ONE.1" => mastery_state(succ: 6, fail: 1, stability: 2.0) }
    e = estimator(s)
    assert_operator e.effective("A.ONE.1", T0 + 30.days), :<, e.effective("A.ONE.1", T0)
    assert e.due?("A.ONE.1", T0 + 30.days)
  end

  test "level estimate uses p_hat, not the decayed value, so a long break does not lower the level" do
    states = {}
    small_catalog.select { |i| i.cefr == "A1" }.each { |i| states[i.code] = mastery_state(succ: 3, fail: 0) }
    e = estimator(states)
    assert_equal e.level_estimate(T0, attempts: 21).level, e.level_estimate(T0 + 200.days, attempts: 21).level
  end
end
