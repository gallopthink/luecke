require "test_helper"

class Content::SeedLoaderTest < ActiveSupport::TestCase
  # Seeds the Ambiguity validator rejects on purpose; empty since seed.0701 and seed.0714 got a "Wo ...?" cue (linguist round 3).
  KNOWN_REJECTED = [].freeze

  setup { sync_rule_contexts! }

  def seed_rows = Exercise.where(source: "seed", source_ref: registry.seeds.all.map(&:id))

  def seed_file(dir, take: 3)
    raw = YAML.safe_load_file(File.join(Grammar::Data.dir, "seed_sentences.yaml"), aliases: true)
    raw["sentences"] = raw["sentences"].first(take)
    yield raw["sentences"] if block_given?
    path = File.join(dir, "seed_sentences.yaml")
    File.write(path, raw.to_yaml)
    path
  end

  test "a seed that left the bank is retired by a full load, a subset load never retires" do
    Content::SeedLoader.load!
    gone = Exercise.find_by!(source: "seed", source_ref: "seed.0002")
    gone.update_columns(source_ref: "seed.9999")
    Dir.mktmpdir { |dir| Content::SeedLoader.load!(seed_file(dir)) }
    assert_equal "active", gone.reload.status, "a subset load leaves it alone"
    Content::SeedLoader.load!
    assert_equal "retired", gone.reload.status
  end

  test "imports the whole seed bank, matches the engine, and a second load changes nothing" do
    res = Content::SeedLoader.load!
    expected = registry.seeds.all.size - KNOWN_REJECTED.size
    assert_equal KNOWN_REJECTED.sort, res.failed.map { |f| f[:id] }.sort
    assert_equal expected, res.created
    assert_equal expected, seed_rows.count

    seed_rows.find_each do |ex|
      inflected = registry.inflector.inflect(ex.gap)
      assert_equal inflected.variants, ex.answers, ex.source_ref
      assert_equal inflected.chips, ex.chips, ex.source_ref
      assert_equal registry.inflector.rc_codes(inflected)[:codes].sort, ex.rule_contexts.pluck(:code).sort, ex.source_ref
      assert_includes 1..5, ex.tier
      assert_equal true, ex.validator_results["verified"]
    end

    again = Content::SeedLoader.load!
    assert_equal [ 0, 0, expected ], [ again.created, again.updated, again.unchanged ]
    assert_equal expected, seed_rows.count
  end

  test "an imported seed carries tags, frame, number cue, band and tier per 6.4" do
    Dir.mktmpdir { |dir| Content::SeedLoader.load!(seed_file(dir)) }
    ex = Exercise.find_by!(source: "seed", source_ref: "seed.0001")
    s = seed("seed.0001")
    assert_equal "active", ex.status
    assert_equal s.answers, ex.answers
    assert_equal s.frame, ex.frame_id
    assert_equal s.primary, ex.primary_rule_context.code
    assert_equal s.rc.sort, ex.rule_contexts.pluck(:code).sort
    assert_equal s.cefr, ex.cefr
    assert_equal ex.primary_rule_context.points_band, ex.points_band
    assert_equal false, ex.unverified
    assert_equal s.number_forced_by["kind"], ex.validator_results["number_cue"]["kind"]
    assert_equal 1, ex.exercise_rule_contexts.where(role: "primary").count
    assert_equal Content::Tier.compute(chip_count: ex.chips.size, trap: ex.trap, frame_cefr: registry.frames.find(ex.frame_id)&.cefr || ex.cefr), ex.tier
    assert_equal ex.token_info.size, ex.answers.first.split.size
  end

  test "a changed seed is updated in place and bumps content_version; a retired seed stays retired" do
    Dir.mktmpdir { |dir| Content::SeedLoader.load!(seed_file(dir)) }
    ex = Exercise.find_by!(source_ref: "seed.0002")
    Content::Pool.retire!(ex)
    Dir.mktmpdir do |dir|
      path = seed_file(dir) { |rows| rows.find { |h| h["id"] == "seed.0002" }["sentence"].sub!("Im Büro", "Im Betrieb") }
      res = Content::SeedLoader.load!(path)
      assert_equal 1, res.updated
    end
    ex.reload
    assert_equal 2, ex.content_version
    assert_match(/Im Betrieb/, ex.sentence_before)
    assert_equal "retired", ex.status
    assert_equal 1, ex.exercise_rule_contexts.where(role: "primary").count
  end

  test "a seed whose declared answer disagrees with the engine is reported and not loaded" do
    Dir.mktmpdir do |dir|
      path = seed_file(dir) { |rows| rows[0]["answers"] = [ "den Chef" ] }
      res = Content::SeedLoader.load!(path)
      assert_equal [ "seed.0001" ], res.failed.map { |f| f[:id] }
      assert_equal "answer_mismatch", res.failed.first[:reason]
      assert_equal 2, res.created
      assert_not res.ok?
    end
  end

  test "an exact duplicate of an existing exercise is refused" do
    Dir.mktmpdir do |dir|
      path = seed_file(dir, take: 2) do |rows|
        rows[1]["sentence"] = rows[0]["sentence"]
        rows[1]["gap"] = rows[0]["gap"]
        rows[1]["answers"] = rows[0]["answers"]
        rows[1]["chips"] = rows[0]["chips"]
        rows[1]["rc"] = rows[0]["rc"]
        rows[1]["primary"] = rows[0]["primary"]
        rows[1]["number_forced_by"] = rows[0]["number_forced_by"]
        rows[1]["trigger"] = rows[0]["trigger"]
      end
      res = Content::SeedLoader.load!(path)
      assert_equal 1, res.created
      assert_equal [ "duplicate" ], res.failed.map { |f| f[:reason] }
    end
  end
end
