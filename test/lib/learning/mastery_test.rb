require "test_helper"

class Learning::MasteryTest < ActiveSupport::TestCase
  include LearningFactory

  P = Learning::Params.default
  M = Learning::Mastery

  def step(state, correct, at: T0, weight: 1.0) = M.update(state, correct: correct, weight: weight, at: at, params: P)

  test "a correct answer raises p_hat and a wrong answer lowers it (AC-13)" do
    base = mastery_state(succ: 3, fail: 2)
    up = step(base, true)
    down = step(base, false)
    assert_operator M.p_hat(up, prior: 0.5, params: P), :>, M.p_hat(base, prior: 0.5, params: P)
    assert_operator M.p_hat(down, prior: 0.5, params: P), :<, M.p_hat(base, prior: 0.5, params: P)
  end

  test "evidence is forgotten by gamma per attempt and weighted" do
    s = step(step(nil, true), false, weight: 0.5)
    assert_in_delta 0.92, s.succ, 1e-12
    assert_in_delta 0.5, s.fail, 1e-12
    assert_equal 2, s.n
    assert_equal 1, s.n_correct
  end

  test "p_hat blends the prior with k pseudo-counts" do
    s = mastery_state(succ: 1, fail: 1)
    assert_in_delta (1 + (2 * 0.6)) / 4.0, M.p_hat(s, prior: 0.6, params: P), 1e-12
    assert_in_delta 0.6, M.p_hat(nil, prior: 0.6, params: P), 1e-12
  end

  test "stability doubles on correct, grows x3.5 from the third correct in a row (cap 180) and halves on wrong (floor 0.5)" do
    s = nil
    stabilities = 9.times.map { (s = step(s, true)).stability }
    assert_equal [ 2.0, 4.0, 14.0, 49.0, 171.5, 180.0, 180.0, 180.0, 180.0 ], stabilities
    w = nil
    assert_equal [ 0.5, 0.5 ], 2.times.map { (w = step(w, false)).stability }
  end

  test "due_at is last_seen + stability * log2(1/theta) days" do
    s = step(nil, true)
    expected = T0 + (2.0 * Math.log2(1 / 0.85) * 86_400)
    assert_in_delta expected.to_f, s.due_at.to_f, 1e-6
    assert_in_delta expected.to_f, Learning::Scheduler.due_at(s, P).to_f, 1e-6
  end

  test "AC-14: 30 days without practice make the effective mastery strictly lower and the RC due" do
    fixture = mastery_state(succ: 6.0, fail: 1.0, stability: 2.0, last_seen_at: T0)
    assert_operator M.p_hat(fixture, prior: 0.6, params: P), :>, 0, "fixture must have p_hat > 0 or the test proves nothing"
    now = M.effective(fixture, prior: 0.6, at: T0, params: P)
    later = M.effective(fixture, prior: 0.6, at: T0 + 30.days, params: P)
    assert_operator later, :<, now
    assert_in_delta M.p_hat(fixture, prior: 0.6, params: P) * 0.6, later, 1e-4 # retention ~ 2^-15, so the floor lambda remains
    refute Learning::Scheduler.due?(fixture, T0 + 1.hour, P)
    assert Learning::Scheduler.due?(fixture, T0 + 30.days, P)
  end

  test "retention is 1 right after practice and halves every stability period" do
    s = mastery_state(succ: 2, fail: 0, stability: 4.0)
    assert_in_delta 1.0, M.retention(s, T0), 1e-12
    assert_in_delta 0.5, M.retention(s, T0 + 4.days), 1e-9
    assert_in_delta 1.0, M.retention(s, T0 - 1.day), 1e-12 # clock going backwards never boosts
  end

  test "classification thresholds weak <= 0.35, mid < 0.55, good < 0.75, secure >= 0.75" do
    assert_equal :weak, M.classify(0.35)
    assert_equal :mid, M.classify(0.36)
    assert_equal :good, M.classify(0.55)
    assert_equal :good, M.classify(0.7499)
    assert_equal :secure, M.classify(0.75)
  end

  test "folding events equals incremental updates and is deterministic (replay safety)" do
    rng = Random.new(3)
    events = Array.new(40) { |i| { correct: rng.rand < 0.6, weight: rng.rand < 0.2 ? 0.5 : 1.0, at: T0 + (i * 3).hours } }
    incremental = events.reduce(nil) { |s, e| M.update(s, **e, params: P) }
    assert_equal incremental, M.fold(events, params: P)
    assert_equal M.fold(events, params: P), M.fold(events, params: P)
  end

  test "the recent window keeps at most 5 outcomes" do
    s = nil
    7.times { |i| s = step(s, i.even?) }
    assert_operator s.recent.size, :<=, 5
  end

  test "tier ladder: +1 after two accurate answers, up to 5, and the window is cleared on change" do
    s = nil
    tiers = 10.times.map { (s = step(s, true)).tier }
    assert_equal [ 1, 2, 2, 3, 3, 4, 4, 5, 5, 5 ], tiers
    assert_equal "", step(step(nil, true), true).recent
  end

  test "tier ladder: -1 after three misses in the window, never below 1" do
    s = mastery_state(succ: 4, fail: 0, tier: 3, recent: "11")
    s = step(step(step(s, false), false), false)
    assert_equal 2, s.tier
    s = nil
    5.times { s = step(s, false) }
    assert_equal 1, s.tier
  end

  test "AC-18: no tier increase while own mastery is weak (<= 0.35)" do
    s = mastery_state(succ: 0.5, fail: 20, tier: 1, recent: "0")
    s = step(step(s, true), true)
    assert_operator M.p_hat(s, prior: 0.6, params: P), :<=, 0.35
    assert_equal 1, s.tier
  end

  test "an unattributable error (weight 0.5) counts half" do
    full = step(nil, false)
    half = step(nil, false, weight: 0.5)
    assert_in_delta full.fail / 2, half.fail, 1e-12
  end

  test "a correct answer right after a miss counts less and does not lengthen the interval" do
    t0 = Time.utc(2026, 10, 1, 12)
    missed = Learning::Mastery.update(nil, correct: false, at: t0)
    soon = Learning::Mastery.update(missed, correct: true, at: t0 + 120)
    later = Learning::Mastery.update(missed, correct: true, at: t0 + 3600)
    assert_in_delta 0.4, soon.succ, 1e-9
    assert_equal missed.stability, soon.stability
    assert_in_delta 1.0, later.succ, 1e-9
    assert_operator later.stability, :>, missed.stability
  end
end
