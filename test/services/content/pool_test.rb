require "test_helper"

class Content::PoolTest < ActiveSupport::TestCase
  setup { sync_rule_contexts! }

  def insert(id = "seed.0001", **opts)
    c = candidate_from_seed(id)
    report = run_pipeline(c, source: :seed)
    [ c, report, Content::Pool.insert!(c, report, source: :seed, source_ref: opts.fetch(:ref, id)) ]
  end

  test "insert! stores the derived fields, the primary tag and secondary tags with slots" do
    _c, report, ex = insert("seed.0001")
    assert_equal "active", ex.status
    assert_not_nil ex.activated_at
    assert_equal report.derived[:digest], ex.normalized_digest
    assert_equal "ART.NOM.M.DEF", ex.primary_rule_context.code
    adj = Grammar::SeedSentences.new(YAML.safe_load_file(File.join(Grammar::Data.dir, "seed_sentences.yaml"), aliases: true)).all.find { |s| s.rc.size > 1 }
    _c2, _r2, multi = insert(adj.id)
    roles = multi.exercise_rule_contexts.order(:role).pluck(:role)
    assert_equal 1, roles.count("primary")
    assert_operator roles.size, :>, 1
    assert multi.exercise_rule_contexts.all? { |e| e.slots.is_a?(Array) && e.slots.any? }
  end

  test "an exact duplicate raises Duplicate and creates nothing" do
    insert("seed.0001")
    c = candidate_from_seed("seed.0001")
    report = run_pipeline(c, source: :seed)
    assert_no_difference "Exercise.count" do
      assert_raises(Content::Pool::Duplicate) { Content::Pool.insert!(c, report, source: :seed, source_ref: "other") }
    end
  end

  test "a rejected-but-structurally-valid candidate is kept as rejected with its reasons; an early failure is not stored" do
    insert("seed.0001")
    near = candidate_from_seed("seed.0001", sentence_after: "mir eine E-Mail!", frame_id: nil)
    report = run_pipeline(near, source: :seed, view: Content::PoolView.new)
    assert_equal "near_duplicate", report.reason
    ex = Content::Pool.insert!(near, report, source: :mock)
    assert_equal "rejected", ex.status
    assert_equal false, ex.validator_results["ok"]
    assert_equal "near_duplicate", ex.validator_results["results"].last["reason"]
    assert_nil ex.activated_at

    broken = candidate_from_seed("seed.0001", sentence_before: " ")
    assert_nil Content::Pool.insert!(broken, run_pipeline(broken, source: :seed), source: :mock)
  end

  test "servable hides what the user reported; supply counts unseen servable items" do
    _c, _r, a = insert("seed.0001")
    _c, _r, b = insert("seed.0002")
    rc = a.primary_rule_context
    user = create_guest
    assert_includes Content::Pool.servable(rc: rc.code, user: user), a
    ErrorReport.create!(kind: "sentence", exercise: a, user: user, category: "other", reporter_kind: "guest", counted: true)
    assert_not_includes Content::Pool.servable(rc: rc.code, user: user), a
    assert_includes Content::Pool.servable(rc: rc.code, user: create_guest), a
    ErrorReport.create!(kind: "sentence", exercise: b, user: user, category: "other", reporter_kind: "guest", counted: false)
    assert_equal b.primary_rule_context_id == rc.id ? 1 : 0, (Content::Pool.servable(rc: rc.code, user: user).to_a & [ b ]).size
  end

  test "flag, reactivate and retire move an exercise through its states" do
    _c, _r, ex = insert("seed.0001")
    Content::Pool.flag!(ex)
    assert_equal "flagged", ex.reload.status
    assert_not_nil ex.flagged_at
    assert_empty Content::Pool.servable(rc: ex.primary_rule_context.code).where(id: ex.id)
    Content::Pool.reactivate!(ex)
    assert_equal "active", ex.reload.status
    Content::Pool.retire!(ex)
    assert_equal "retired", ex.reload.status
    assert_not_nil ex.retired_at
    stats = Content::Pool.stats
    assert stats[:by_status].key?("retired")
  end

  test "PoolView answers the questions the validators ask" do
    _c, report, ex = insert("seed.0001")
    view = Content::PoolView.new
    assert view.digest?(report.derived[:digest])
    assert_not view.digest?("0" * 64)
    items = view.items_for_rc("ART.NOM.M.DEF")
    assert_equal ex.frame_id, items.first[:frame_id]
    assert_equal ex.answers.first, items.first[:answer]
    assert_equal({ ex.frame_id => 1 }, view.frame_counts("ART.NOM.M.DEF"))
  end
end
