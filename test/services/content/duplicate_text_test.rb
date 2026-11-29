require "test_helper"

# QA D-5: one visible sentence (before + ___ + after) enters the pool once, whatever the gap answer.
class Content::DuplicateTextTest < ActiveSupport::TestCase
  setup { sync_rule_contexts! }

  def insert(cand, spec: nil, source: :mock)
    report = run_pipeline(cand, source: source, spec: spec, view: Content::PoolView.new)
    [ report, (Content::Pool.insert!(cand, report, source: source, spec: spec) if report.ok?) ]
  end

  test "an inserted row stores the digest of its visible text" do
    first = Content::Generators::Mock.new.generate(Content::Spec.new(rc_codes: [ "ART.DAT.M.DEF" ], cefr: "A1", count: 1, seed: 5)).candidates.first
    report, ex = insert(first)
    assert report.ok?, report.failure.inspect
    assert_equal Content::Pool.text_digest(first.sentence_before, first.sentence_after), ex.text_digest
  end

  test "dedup validator: a view that knows the text rejects with duplicate_text" do
    cand = candidate_from_seed("seed.0001")
    text = Content::Pool.text_digest(cand.sentence_before, cand.sentence_after)
    view = Class.new(Content::Validators::EmptyView) { define_method(:text_digest?) { |d, _rc = nil| d == text } }.new
    report = run_pipeline(cand, source: :seed, view: view)
    assert_not report.ok?
    assert_equal "dedup", report.failure.name
    assert_equal "duplicate_text", report.reason
  end

  test "Pool.insert! raises Duplicate for a live row with the same text and never stores the duplicate as rejected" do
    cand = candidate_from_seed("seed.0001")
    report = run_pipeline(cand, source: :seed)
    Content::Pool.insert!(cand, report, source: :seed, source_ref: "seed.0001")
    twin = candidate_from_seed("seed.0001")
    report2 = run_pipeline(twin, source: :seed)
    assert_raises(Content::Pool::Duplicate) { Content::Pool.insert!(twin, report2, source: :mock) }
    assert_equal 1, Exercise.where(text_digest: report.derived[:text_digest]).count
  end

  test "a retired row does not block the text" do
    cand = candidate_from_seed("seed.0001")
    report = run_pipeline(cand, source: :seed)
    ex = Content::Pool.insert!(cand, report, source: :seed, source_ref: "seed.0001")
    Content::Pool.retire!(ex)
    assert_not Content::PoolView.new.text_digest?(report.derived[:text_digest]), "retired rows do not block the text"
  end

  test "SeedLoader: a later seed with the text of an earlier one is reported as duplicate_text and not loaded" do
    Dir.mktmpdir do |dir|
      raw = YAML.safe_load_file(File.join(Grammar::Data.dir, "seed_sentences.yaml"), aliases: true)
      a = raw["sentences"].first
      b = Marshal.load(Marshal.dump(a)).merge("id" => "seed.9999")
      raw["sentences"] = [ a, b ]
      path = File.join(dir, "seed_sentences.yaml")
      File.write(path, raw.to_yaml)
      res = Content::SeedLoader.load!(path)
      assert_equal 1, res.created
      assert_equal [ "seed.9999" ], res.failed.map { |f| f[:id] }
      assert_includes %w[duplicate duplicate_text], res.failed.first[:reason]
    end
  end

  test "retire_duplicate_texts! keeps the seed (else the oldest) and retires the rest" do
    base = candidate_from_seed("seed.0001")
    report = run_pipeline(base, source: :seed)
    seed = Content::Pool.insert!(base, report, source: :seed, source_ref: "seed.0001")
    clones = 2.times.map do |i|
      c = seed.dup
      c.public_id = "ex_DUPTEXT#{i}000000000"[0, 20]
      c.source = "mock"
      c.source_ref = nil
      c.normalized_digest = "dupdigest#{i}"
      c.save!
      c
    end
    other = exercises(:dat_1)
    assert_equal 2, Content::Pool.retire_duplicate_texts!
    assert seed.reload.status_active?
    assert(clones.all? { |c| c.reload.status_retired? })
    assert other.reload.status_active?
    assert_equal 0, Content::Pool.retire_duplicate_texts!
  end

  test "mock fill never puts the same visible text into one rule-context twice" do
    Content::MockFiller.new(per_rc: 12, seed: 3).call(rc_codes: %w[ART.DAT.M.DEF ART.AKK.F.DEF])
    pairs = Exercise.status_active.where(source: "mock").pluck(:primary_rule_context_id, :text_digest)
    assert_operator pairs.size, :>, 10
    assert_equal pairs.uniq.size, pairs.size
  end

  test "the same text under another primary rule-context is allowed, in the same one it is not (D-4 supply)" do
    cand = candidate_from_seed("seed.0001")
    report = run_pipeline(cand, source: :seed)
    ex = Content::Pool.insert!(cand, report, source: :seed, source_ref: "seed.0001")
    digest = report.derived[:text_digest]
    view = Content::PoolView.new
    assert view.text_digest?(digest, report.derived[:primary_rc])
    assert view.text_digest?(digest)
    other = (RuleContext.where.not(id: ex.primary_rule_context_id).first.code)
    assert_not view.text_digest?(digest, other)
  end
end
