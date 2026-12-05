require "test_helper"

# AC-18 to AC-21, AC-23 on the pure chooser with a MemoryPool.
class Learning::ExerciseChooserTest < ActiveSupport::TestCase
  include LearningFactory

  RC = "A.ONE.1".freeze

  setup do
    @catalog = small_catalog
    @params = Learning::Params.default
  end

  # Serve `n` exercises of `rc` in `sessions` sessions of `per_session` picks, recording history like the real flow.
  # Returns [Array<Choice>, final state]. `answer:` is called with each choice and may return true/false/nil (no answer applied).
  def drill(pool, n_sessions:, per_session:, rc: RC, seed: 1, state: nil, answer: nil, coverage: Learning::FrameCoverage.new({}))
    state ||= empty_state(@catalog)
    rng = Random.new(seed)
    all = []
    n_sessions.times do |s|
      items = []
      per_session.times do
        ctx = Learning::SessionContext.new(key: s, items: items, focus: [], drill_total: per_session)
        choice = Learning::ExerciseChooser.choose(rc_code: rc, state: state, session: ctx, pool: pool, rng: rng, params: @params, coverage: coverage)
        assert choice, "pool unexpectedly exhausted (session #{s})"
        pick = Learning::Pick.new(rc_code: rc, candidate: choice.candidate, slot_kind: "drill", planned_kind: "drill", fallback: choice.fallback,
                                  relaxed: choice.relaxed, cause: choice.cause)
        state = Learning::Selection.record_served(state, pick)
        items << state.recent_served.first
        all << choice
        result = answer&.call(choice)
        unless result.nil?
          state = Learning::Selection.apply_outcomes(state, [ { rc_code: rc, correct: result, weight: 1.0 } ], at: state.now + (all.size * 30), params: @params)
        end
      end
    end
    [ all, state ]
  end

  test "AC-19: no exercise twice within the last 50 served, and none repeated while unseen ones remain" do
    pool = memory_pool(@catalog, per_rc: 120, frames: 30)
    choices, = drill(pool, n_sessions: 10, per_session: 10)
    ids = choices.map { |c| c.candidate.id }
    assert_equal 100, ids.size
    assert_equal ids.uniq.size, ids.size, "an unseen exercise existed for every pick, so no repeats are allowed at all"
    ids.each_with_index { |id, i| refute_includes ids[[ i - 50, 0 ].max...i], id }
  end

  test "AC-19: once the unseen exercises are used up, repeats stay outside the last 10 (and prefer the least recently seen)" do
    pool = Learning::MemoryPool.new(memory_pool(@catalog, per_rc: 30, frames: 15).candidates(RC)) # no neighbour RC to fall back to
    choices, = drill(pool, n_sessions: 8, per_session: 10)
    ids = choices.map { |c| c.candidate.id }
    ids.each_with_index { |id, i| refute_includes ids[[ i - 10, 0 ].max...i], id }
    assert_equal ids.first(30).uniq.size, 30
    late = choices.last(50).select { |c| c.fallback == :least_recent }
    assert_operator late.size, :>, 0
    assert(late.all? { |c| c.cause == :supply })
  end

  test "AC-20: in a session with k >= 4 picks of one RC frames are distinct, lemmas do not repeat within 5, >= min(k,3) domains, >= 2 registers for k >= 6" do
    pool = memory_pool(@catalog, per_rc: 40, frames: 12)
    20.times do |seed|
      choices, = drill(pool, n_sessions: 1, per_session: 6, seed: seed)
      c = choices.map(&:candidate)
      assert_equal 6, c.map(&:frame_id).uniq.size, "seed #{seed}: frames"
      c.each_cons(5) { |w| assert_equal 5, w.map(&:head_lemma).uniq.size, "seed #{seed}: lemma window" }
      assert_operator c.map(&:domain).uniq.size, :>=, 3, "seed #{seed}: domains"
      assert_operator c.map(&:register).uniq.size, :>=, 2, "seed #{seed}: registers"
      assert(choices.all? { |ch| ch.relaxed.empty? }, "seed #{seed}: nothing should need relaxing")
    end
  end

  test "AC-21: across 5 sessions of the same RC no frame repeats within the last W = min(15, F-1) picks and no lemma within 10" do
    pool = memory_pool(@catalog, per_rc: 80, frames: 20)
    choices, = drill(pool, n_sessions: 5, per_session: 6, seed: 4)
    c = choices.map(&:candidate)
    w = Learning::FrameCoverage.window_for_count(20) # 15
    c.each_with_index do |cand, i|
      refute_includes c[[ i - w, 0 ].max...i].map(&:frame_id), cand.frame_id, "pick #{i}"
      refute_includes c[[ i - 10, 0 ].max...i].map(&:head_lemma), cand.head_lemma, "pick #{i}: lemma"
    end
  end

  test "AC-21: the window comes from data/grammar/frame_coverage.yaml and shrinks when frames are scarce, never emptying the set" do
    rc = "ADJ.GEN.N.STRONG"
    coverage = Learning::FrameCoverage.new(rc => { "frames_band" => 3 }) # scarce fixture: frames_band 3 -> W = 2
    catalog = Learning::Catalog.from_rows([ { code: rc, rule_code: "ADJ.GEN", parent_code: "ADJ.GEN", topic: "genitiv", cefr: "C1", position: 1 } ])
    cands = Array.new(60) { |i| Learning::Candidate.build(id: i, primary_rc: rc, frame_id: "f#{i % 3}", tier: 1, head_lemma: "n#{i}", domain: "d#{i % 7}", register: %w[a b c][i % 3]) }
    pool = Learning::MemoryPool.new(cands)
    state = empty_state(catalog)
    rng = Random.new(2)
    frames = []
    12.times do |i|
      ctx = Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 6)
      choice = Learning::ExerciseChooser.choose(rc_code: rc, state: state, session: ctx, pool: pool, rng: rng, params: @params, coverage: coverage)
      refute_nil choice
      frames << choice.candidate.frame_id
      pick = Learning::Pick.new(rc_code: rc, candidate: choice.candidate, slot_kind: "drill", planned_kind: "drill", fallback: nil, relaxed: [], cause: nil)
      state = Learning::Selection.record_served(state, pick)
      assert_equal 2, coverage.window(rc)
      refute_includes frames[[ i - 2, 0 ].max...i], frames[i], "pick #{i}: window of 2 on 3 frames"
    end
  end

  test "frame exhaustion inside a session is reported as :frame_exhausted (no top-up) and still serves an exercise" do
    cands = Array.new(30) { |i| Learning::Candidate.build(id: i, primary_rc: RC, frame_id: "f#{i % 2}", tier: 1, head_lemma: "n#{i}", domain: "d#{i % 5}", register: %w[a b c][i % 3]) }
    pool = Learning::MemoryPool.new(cands)
    choices, = drill(pool, n_sessions: 1, per_session: 6)
    assert_equal 6, choices.size
    exhausted = choices.select { |c| c.cause == :frame_exhausted }
    assert_operator exhausted.size, :>=, 4, "two frames cannot give six distinct frames"
    assert(exhausted.none? { |c| c.cause == :supply })
  end

  test "AC-18: with mastery >= 0.8 over the last 5 attempts the tier never drops and rises at least once in 5 selections until tier 5" do
    pool = memory_pool(@catalog, per_rc: 100, frames: 25)
    start = mastery_state(succ: 6, fail: 0, tier: 1, stability: 8.0, last_seen_at: T0)
    state = empty_state(@catalog, states: { RC => start })
    choices, = drill(pool, n_sessions: 3, per_session: 5, state: state, answer: ->(_) { true })
    tiers = choices.map { |c| c.candidate.tier }
    assert_equal tiers.sort, tiers.sort # sanity
    tiers.each_cons(2) { |a, b| assert_operator b, :>=, a, "tiers must not decrease: #{tiers.inspect}" }
    tiers.each_cons(5) { |w| assert_operator w.last, :>, w.first, "no increase within 5 selections: #{w.inspect}" if w.first < 5 }
    assert_equal 5, tiers.last
  end

  test "AC-18: with mastery <= 0.35 the tier does not increase" do
    pool = memory_pool(@catalog, per_rc: 100, frames: 25)
    weak = mastery_state(succ: 0.5, fail: 8, tier: 1, last_seen_at: T0)
    state = empty_state(@catalog, states: { RC => weak })
    choices, final = drill(pool, n_sessions: 2, per_session: 5, state: state, answer: ->(_) { false })
    assert_equal [ 1 ], choices.map { |c| c.candidate.tier }.uniq
    assert_equal 1, final.states[RC].tier
  end

  test "never serves a tier below the previous one unless the tier was demoted" do
    pool = memory_pool(@catalog, per_rc: 100, frames: 25)
    state = empty_state(@catalog, states: { RC => mastery_state(succ: 5, fail: 0, tier: 4, last_seen_at: T0) })
    choices, = drill(pool, n_sessions: 1, per_session: 5, state: state)
    assert_operator choices.map { |c| c.candidate.tier }.min, :>=, 4
    demoted = empty_state(@catalog, states: { RC => mastery_state(succ: 5, fail: 3, tier: 2, last_seen_at: T0) },
                                    recent_served: [ Learning::Served.new(exercise_id: "x", rc_code: RC, frame_id: "q", head_lemma: "q", domain: "d", register: "r", tier: 4, slot_kind: "drill") ])
    ch, = drill(pool, n_sessions: 1, per_session: 1, state: demoted)
    assert_equal 2, ch.first.candidate.tier
  end

  test "exercises hidden for the learner (counted reports) are never served" do
    pool = memory_pool(@catalog, per_rc: 10, frames: 10)
    hidden = pool.candidates(RC).first(9).map(&:id).to_set
    state = empty_state(@catalog, excluded_ids: hidden)
    choice = Learning::ExerciseChooser.choose(rc_code: RC, state: state, session: Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 6),
                                              pool: pool, rng: Random.new(1), params: @params)
    assert_equal pool.candidates(RC).last.id, choice.candidate.id
    all_hidden = empty_state(@catalog, excluded_ids: pool.candidates(RC).map(&:id).to_set)
    none = Learning::ExerciseChooser.choose(rc_code: RC, state: all_hidden, session: Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 6),
                                            pool: pool, rng: Random.new(1), params: @params)
    refute_equal RC, none&.rc_code, "falls back to a neighbour RC, never to a hidden exercise"
  end

  test "an RC without any exercise falls back to a neighbour RC of the same parent (AC-23)" do
    pool = memory_pool(@catalog, per_rc: 10, frames: 10)
    thin = Learning::MemoryPool.new(pool.all.reject { |c| c.primary_rc == RC })
    choice = Learning::ExerciseChooser.choose(rc_code: RC, state: empty_state(@catalog), session: Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 6),
                                              pool: thin, rng: Random.new(1), params: @params)
    assert_equal :neighbour, choice.fallback
    assert_match(/\AA\.ONE\./, choice.candidate.primary_rc)
  end

  test "no exercise anywhere returns nil" do
    empty = Learning::MemoryPool.new([])
    assert_nil Learning::ExerciseChooser.choose(rc_code: RC, state: empty_state(@catalog), session: Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 6),
                                                pool: empty, rng: Random.new(1), params: @params)
  end

  test "the same seed yields the same sequence" do
    pool = memory_pool(@catalog, per_rc: 60, frames: 15)
    a, = drill(pool, n_sessions: 2, per_session: 6, seed: 9)
    b, = drill(pool, n_sessions: 2, per_session: 6, seed: 9)
    assert_equal a.map { |c| c.candidate.id }, b.map { |c| c.candidate.id }
  end

  # ---- QA defects D-2, D-4, D-5, D-6 -------------------------------------------------------------------------

  test "AC-11/D-2: a new learner's very first exercise is always A1, whatever the RC offers" do
    cands = Array.new(20) { |i| Learning::Candidate.build(id: "x#{i}", primary_rc: RC, frame_id: "f#{i}", tier: 1, cefr: i < 10 ? "A2" : "A1", head_lemma: "n#{i}") }
    pool = Learning::MemoryPool.new(cands)
    30.times do |seed|
      ctx = Learning::SessionContext.new(key: seed, items: [], focus: [], drill_total: 6)
      choice = Learning::ExerciseChooser.choose(rc_code: RC, state: empty_state(@catalog), session: ctx, pool: pool, rng: Random.new(seed), params: @params)
      assert_equal "A1", choice.candidate.cefr
    end
    only_a2 = Learning::MemoryPool.new(cands.select { |c| c.cefr == "A2" })
    ctx = Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 6)
    assert_nil Learning::ExerciseChooser.choose(rc_code: RC, state: empty_state(@catalog), session: ctx, pool: only_a2, rng: Random.new(1), params: @params),
               "no A2 sentence is ever the first exercise (the selector then tries another RC)"
    later = empty_state(@catalog, attempts_count: 3)
    assert Learning::ExerciseChooser.choose(rc_code: RC, state: later, session: ctx, pool: only_a2, rng: Random.new(1), params: @params), "only the first exercise is capped"
  end

  test "AC-21/D-4: the frame and noun windows of the target RC hold on the neighbour fallback path" do
    sibling = (@catalog.neighbours(RC).first or flunk("small_catalog has no neighbour")).code
    own = Array.new(4) { |i| Learning::Candidate.build(id: "o#{i}", primary_rc: RC, frame_id: "fo#{i}", tier: 1, head_lemma: "own#{i}", domain: "d#{i}", register: %w[a b c][i % 3]) }
    nb = Array.new(60) { |i| Learning::Candidate.build(id: "n#{i}", primary_rc: sibling, frame_id: "fn#{i % 20}", tier: 1, head_lemma: "noun#{i % 20}", domain: "d#{i % 5}", register: %w[a b c][i % 3]) }
    pool = Learning::MemoryPool.new(own + nb)
    coverage = Learning::FrameCoverage.new({})
    choices, = drill(pool, n_sessions: 8, per_session: 10, coverage: coverage)
    assert_equal 80, choices.size
    frames = choices.map { |c| c.candidate.frame_id }
    nouns = choices.map { |c| c.candidate.head_lemma }
    assert_operator choices.count { |c| c.fallback == :neighbour }, :>, 40, "the own RC has only four exercises"
    # (the frame window shrinks with the frames that are left, so late picks are checked only through the noun window)
    nouns.each_with_index do |n, i|
      next unless nouns[[ i - 10, 0 ].max...i].include?(n)

      assert_includes choices[i].relaxed, :c, "noun window violated at pick #{i} without being relaxed"
    end
    early = (0...40).count { |i| choices[i].fallback == :neighbour && frames[[ i - 15, 0 ].max...i].include?(frames[i]) }
    assert_equal 0, early, "no frame violation on the neighbour path while supply lasts"
  end

  test "D-5: the same sentence text never comes back with a different gap answer inside the no-repeat window" do
    texts = %w[eins zwei drei vier fuenf sechs]
    cands = Array.new(60) { |i| Learning::Candidate.build(id: "t#{i}", primary_rc: RC, frame_id: "f#{i}", tier: 1, head_lemma: "n#{i}", domain: "d#{i % 5}",
                                                          register: %w[a b c][i % 3], text_key: Learning::TextKey.call("Im Raum #{texts[i % 6]}", "steht.")) }
    pool = Learning::MemoryPool.new(cands)
    choices, = drill(pool, n_sessions: 1, per_session: 6)
    keys = choices.map { |c| c.candidate.text_key }
    assert_equal 6, keys.uniq.size, "six distinct sentence texts for six serves"
  end

  test "D-6: a neighbour exercise carries its own rule-context tags, the target never gets the credit" do
    sibling = @catalog.neighbours(RC).first.code
    pool = Learning::MemoryPool.new(Array.new(5) { |i| Learning::Candidate.build(id: "n#{i}", primary_rc: sibling, frame_id: "f#{i}", tier: 1, head_lemma: "n#{i}") })
    ctx = Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 6)
    choice = Learning::ExerciseChooser.choose(rc_code: RC, state: empty_state(@catalog, attempts_count: 5), session: ctx, pool: pool, rng: Random.new(2), params: @params)
    assert_equal :neighbour, choice.fallback
    assert_equal [ sibling ], choice.candidate.rc_codes
    assert_not_includes choice.candidate.rc_codes, RC
  end

  # D-4: a neighbour fallback is recorded under the RC that owns the sentence, so the target's windows must see that history too.
  test "frame and head lemma windows of the target also cover items served from a neighbour rule-context" do
    served = Learning::Served.new(exercise_id: "old", rc_code: "A.ONE.3", frame_id: "fx", head_lemma: "Lx", domain: "alltag", register: "neutral", tier: 1, slot_kind: "drill")
    state = empty_state(@catalog, recent_served: [ served ], served_ids: Set.new([ "old" ]))
    same = Learning::Candidate.build(id: "same", primary_rc: "A.ONE.2", frame_id: "fx", head_lemma: "Lx", domain: "alltag", register: "neutral")
    other = Learning::Candidate.build(id: "other", primary_rc: "A.ONE.2", frame_id: "fy", head_lemma: "Ly", domain: "alltag", register: "neutral")
    pool = Learning::MemoryPool.new([ same, other ])
    ctx = Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 6)
    20.times do |seed|
      choice = Learning::ExerciseChooser.choose(rc_code: RC, state: state, session: ctx, pool: pool, rng: Random.new(seed), params: @params)
      assert_equal "other", choice.candidate.id
      assert_equal :neighbour, choice.fallback
      assert_empty(choice.relaxed & %i[c b_session b_window])
    end
  end

  # D-4: before a hard window gives way, a pool that can make a fresh exercise (mock provider) is asked; a pool that cannot falls through to the relaxation.
  class ReplenishingPool < Learning::MemoryPool
    attr_reader :calls

    def initialize(candidates, fresh)
      super(candidates)
      @fresh = fresh
      @calls = []
    end

    def replenish(rc_code, avoid_frames:, avoid_lemmas:)
      @calls << [ rc_code, avoid_frames, avoid_lemmas ]
      @by_rc[rc_code] << @fresh
      true
    end
  end

  test "the chooser asks the pool for a fresh exercise instead of repeating a frame inside the window" do
    own = Learning::Candidate.build(id: "own", primary_rc: RC, frame_id: "fx", head_lemma: "Lx", domain: "alltag", register: "neutral")
    fresh = Learning::Candidate.build(id: "fresh", primary_rc: RC, frame_id: "fz", head_lemma: "Lz", domain: "alltag", register: "neutral")
    served = Learning::Served.new(exercise_id: "old", rc_code: RC, frame_id: "fx", head_lemma: "Lq", domain: "alltag", register: "neutral", tier: 1, slot_kind: "drill")
    state = empty_state(@catalog, recent_served: [ served ], served_ids: Set.new([ "old" ]))
    ctx = Learning::SessionContext.new(key: 1, items: [], focus: [], drill_total: 6)
    on = @params.with(variety: { replenish: true })
    coverage = Learning::FrameCoverage.new({ RC => { "frames_band" => 16, "window" => 15 } })

    pool = ReplenishingPool.new([ own ], fresh)
    choice = Learning::ExerciseChooser.choose(rc_code: RC, state: state, session: ctx, pool: pool, rng: Random.new(1), params: on, coverage: coverage)
    assert_equal "fresh", choice.candidate.id
    assert_nil choice.fallback
    assert_empty(choice.relaxed & %i[c b_session b_window])
    assert_equal [ [ RC, [ "fx" ], [ "Lq" ] ] ], pool.calls

    off = ReplenishingPool.new([ own ], fresh)
    choice = Learning::ExerciseChooser.choose(rc_code: RC, state: state, session: ctx, pool: off, rng: Random.new(1), params: @params, coverage: coverage)
    assert_equal "own", choice.candidate.id, "replenish is off by default: the old relaxation applies"
    assert_empty off.calls
  end

  test "one template with a different opening still counts as a repeat: the words around the gap are its key" do
    a = Learning::ExerciseChooser.carrier_key(Learning::TextKey.call("Im Alltag unterstützen wir", "gern."))
    b = Learning::ExerciseChooser.carrier_key(Learning::TextKey.call("Im neuen Projekt unterstützen wir", "gern."))
    assert_equal "c:unterstützen wir|gern", a
    assert_equal a, b
    assert_nil Learning::ExerciseChooser.carrier_key(Learning::TextKey.call("Hilf", "."))
  end
end
