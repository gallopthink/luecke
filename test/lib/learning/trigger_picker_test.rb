require "test_helper"

class Learning::TriggerPickerTest < ActiveSupport::TestCase
  include LearningFactory

  def params = Learning::Params.default.with(trigger: { slots: 4 })

  def pool_for(triggers, per: 8)
    cands = triggers.flat_map do |key|
      Array.new(per) do |i|
        Learning::Candidate.build(id: "#{key}##{i}", primary_rc: "A.ONE.1", frame_id: "#{key}.f#{i}", head_lemma: "w#{key}#{i}", cefr: "A1", trigger_key: key)
      end
    end
    Learning::MemoryPool.new(cands)
  end

  def state(focus, **over)
    empty_state(small_catalog, level: "A1", attempts_count: 30, focus_triggers: focus, **over)
  end

  def ctx(items = []) = Learning::SessionContext.new(key: "s", items: items, focus: [], drill_total: 6)

  test "plan: trigger slots replace drill slots, never the first slot" do
    plan = Learning::Plan.build(counts_available: { drill: 5, frontier: 5, review: 5 }, params: params, rng: Random.new(3), triggers: 4)
    assert_equal 10, plan.size
    assert_equal 4, plan.count("trigger")
    assert_equal "drill", plan.first
    assert_operator plan.count("drill"), :>=, 1
  end

  test "plan without a focus is the old plan" do
    a = Learning::Plan.build(counts_available: { drill: 5, frontier: 5, review: 5 }, params: params, rng: Random.new(3))
    b = Learning::Plan.build(counts_available: { drill: 5, frontier: 5, review: 5 }, params: params, rng: Random.new(3), triggers: 0)
    assert_equal a, b
    refute_includes a, "trigger"
  end

  test "the focus words take turns inside a round, none twice in a row" do
    focus = %w[verb:helfen prep:mit verb:danken]
    pool = pool_for(focus)
    items = []
    seq = Array.new(6) do |i|
      pick = Learning::TriggerPicker.pick(state: state(focus), session: ctx(items), pool: pool, rng: Random.new(i), params: params)
      items << Learning::Served.new(exercise_id: pick.candidate.id, rc_code: pick.rc_code, frame_id: pick.candidate.frame_id, head_lemma: pick.candidate.head_lemma,
                                    domain: nil, register: nil, tier: 1, slot_kind: "drill", trigger_key: pick.candidate.trigger_key)
      pick.candidate.trigger_key
    end
    assert_equal focus.sort, seq.uniq.sort
    seq.each_cons(2) { |a, b| refute_equal a, b }
    assert_equal [ 2, 2, 2 ], focus.map { |k| seq.count(k) }
  end

  test "a focus word comes in the forms the learner has not secured, not in long-mastered ones" do
    cands = [ Learning::Candidate.build(id: "euch", primary_rc: "A.ONE.1", frame_id: "f1", head_lemma: "w1", cefr: "A1", trigger_key: "verb:antworten"),
              Learning::Candidate.build(id: "ihnen", primary_rc: "A.TWO.1", frame_id: "f2", head_lemma: "w2", cefr: "A1", trigger_key: "verb:antworten") ]
    states = { "A.ONE.1" => mastery_state(succ: 12, fail: 0, stability: 180), "A.TWO.1" => mastery_state(succ: 2, fail: 6, stability: 0.5) }
    10.times do |i|
      pick = Learning::TriggerPicker.pick(state: state(%w[verb:antworten], states: states), session: ctx, pool: Learning::MemoryPool.new(cands), rng: Random.new(i), params: params)
      assert_equal "ihnen", pick.candidate.id
    end
  end

  test "nothing without attempts or without a focus" do
    pool = pool_for(%w[verb:helfen])
    assert_nil Learning::TriggerPicker.pick(state: state([]), session: ctx, pool: pool, rng: Random.new(1), params: params)
    assert_nil Learning::TriggerPicker.pick(state: state(%w[verb:helfen], attempts_count: 0), session: ctx, pool: pool, rng: Random.new(1), params: params)
  end

  test "exercises above the learner's level and hidden ones are never offered" do
    cands = [ Learning::Candidate.build(id: "hard", primary_rc: "A.ONE.1", frame_id: "f1", cefr: "B1", trigger_key: "verb:helfen"),
              Learning::Candidate.build(id: "hidden", primary_rc: "A.ONE.1", frame_id: "f2", cefr: "A1", trigger_key: "verb:helfen") ]
    st = state(%w[verb:helfen], excluded_ids: Set["hidden"])
    assert_nil Learning::TriggerPicker.pick(state: st, session: ctx, pool: Learning::MemoryPool.new(cands), rng: Random.new(1), params: params)
  end

  test "the selection serves a trigger slot from the focus and records it as a drill item" do
    focus = %w[verb:helfen prep:mit]
    pool = pool_for(focus)
    pick = Learning::Selection.pick(state: state(focus), kind: "trigger", session: ctx, pool: pool, rng: Random.new(2), params: params)
    assert_equal "drill", pick.slot_kind
    assert_equal "trigger", pick.planned_kind
    assert_includes focus, pick.candidate.trigger_key
    served = Learning::Selection.record_served(state(focus), pick).recent_served.first
    assert_equal pick.candidate.trigger_key, served.trigger_key
  end

  test "a trigger slot without any focus degrades to a normal drill pick" do
    catalog = small_catalog
    pool = memory_pool(catalog)
    pick = Learning::Selection.pick(state: empty_state(catalog, level: "A1", attempts_count: 30), kind: "trigger", session: ctx, pool: pool, rng: Random.new(2), params: params)
    assert pick
    assert_equal "trigger", pick.planned_kind
    assert_includes %w[drill frontier review], pick.slot_kind
  end
end
