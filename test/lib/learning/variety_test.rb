require "test_helper"

class Learning::VarietyTest < ActiveSupport::TestCase
  include LearningFactory

  V = Learning::Variety

  def served(frame: "f0", lemma: "n0", domain: "alltag", register: "neutral", tier: 1, rc: "RC")
    Learning::Served.new(exercise_id: SecureRandom.hex(3), rc_code: rc, frame_id: frame, head_lemma: lemma, domain: domain, register: register, tier: tier,
                         slot_kind: "drill")
  end

  def cand(id, frame: "f1", lemma: "n1", domain: "reisen", register: "formal")
    Learning::Candidate.build(id: id, primary_rc: "RC", frame_id: frame, head_lemma: lemma, domain: domain, register: register)
  end

  def ctx(served_rc: [], session_rc: [], session_recent: nil, window: 3)
    V::Context.new(served_rc: served_rc, session_rc: session_rc, session_recent: session_recent || session_rc.reverse, window: window,
                   lemma_window: 10, session_lemma_window: 5)
  end

  test "(b) a frame used earlier in this session is rejected" do
    r = V.filter([ cand(1, frame: "f0"), cand(2, frame: "f1") ], ctx(session_rc: [ served(frame: "f0") ]))
    assert_equal [ 2 ], r.candidates.map(&:id)
    assert_empty r.relaxed
  end

  test "(b) a frame inside the last W served for the RC is rejected, an older one is fine" do
    history = [ served(frame: "f2"), served(frame: "f1"), served(frame: "f0") ] # newest first
    r = V.filter([ cand(1, frame: "f0"), cand(2, frame: "f1") ], ctx(served_rc: history, window: 2))
    assert_equal [ 1 ], r.candidates.map(&:id)
  end

  test "(b) window 0 disables the window filter" do
    r = V.filter([ cand(1, frame: "f0") ], ctx(served_rc: [ served(frame: "f0") ], window: 0))
    assert_equal [ 1 ], r.candidates.map(&:id)
    assert_empty r.relaxed
  end

  test "(c) head lemma: not in the last 10 of the RC, not in the last 5 of the session" do
    history = Array.new(10) { |i| served(lemma: "n#{i}", frame: "x#{i}") }
    assert_equal [ 2 ], V.filter([ cand(1, lemma: "n9"), cand(2, lemma: "n10") ], ctx(served_rc: history)).candidates.map(&:id)
    session = Array.new(6) { |i| served(lemma: "s#{i}", rc: "OTHER") }
    recent = V.filter([ cand(1, lemma: "s5"), cand(2, lemma: "s0") ], ctx(session_recent: session.reverse))
    assert_equal [ 2 ], recent.candidates.map(&:id), "s5 is within the last 5 of the session, s0 is not"
  end

  test "(d) picks 2 and 3 of an RC use a domain not yet used for it" do
    one = [ served(domain: "alltag", frame: "a") ]
    two = one + [ served(domain: "reisen", frame: "b") ]
    cands = [ cand(1, domain: "alltag"), cand(2, domain: "reisen"), cand(3, domain: "essen") ]
    assert_equal [ 2, 3 ], V.filter(cands, ctx(session_rc: one)).candidates.map(&:id)
    assert_equal [ 3 ], V.filter(cands, ctx(session_rc: two)).candidates.map(&:id)
    three = two + [ served(domain: "essen", frame: "c") ]
    assert_equal [ 1, 2, 3 ], V.filter(cands, ctx(session_rc: three)).candidates.map(&:id), "pick 4 is not domain-restricted"
  end

  test "(e) the 4th pick uses a new register when only one has been used" do
    three = Array.new(3) { |i| served(register: "neutral", domain: "d#{i}", frame: "f#{i}") }
    cands = [ cand(1, register: "neutral", frame: "z1"), cand(2, register: "formal", frame: "z2") ]
    assert_equal [ 2 ], V.filter(cands, ctx(session_rc: three)).candidates.map(&:id)
    mixed = three.first(2) + [ served(register: "informal", domain: "z", frame: "z") ]
    assert_equal [ 1, 2 ], V.filter(cands, ctx(session_rc: mixed)).candidates.map(&:id)
  end

  test "filters are relaxed in the order e, d, c, b_session, b_window and the result says which" do
    only = [ cand(1, frame: "f0", lemma: "n0", domain: "alltag", register: "neutral") ]
    history = [ served(frame: "f0", lemma: "n0", domain: "alltag", register: "neutral") ]
    r = V.filter(only, ctx(served_rc: history, session_rc: history))
    assert_equal [ 1 ], r.candidates.map(&:id)
    assert_equal %i[e d c b_session b_window], r.relaxed
    assert_equal :frame_exhausted, r.cause
  end

  test "cause: a domain or lemma shortage is a supply problem, a frame shortage is frame exhaustion" do
    one = [ served(domain: "alltag", frame: "a") ]
    r = V.filter([ cand(1, domain: "alltag", frame: "z") ], ctx(session_rc: one))
    assert_equal %i[e d], r.relaxed
    assert_equal :supply, r.cause
    r2 = V.filter([ cand(1, frame: "a") ], ctx(session_rc: one))
    assert_equal :frame_exhausted, r2.cause
    assert_nil V.filter([ cand(1) ], ctx).cause
  end

  test "relax: false returns an empty result instead of relaxing" do
    r = V.filter([ cand(1, frame: "f0") ], ctx(session_rc: [ served(frame: "f0") ]), relax: false)
    assert_empty r.candidates
    assert_empty r.relaxed
  end
end
