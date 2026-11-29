require "test_helper"

# The real-life shift: personal-life domains dominate, the colloquial register is written in standard Hochdeutsch, regional words are tagged.
class Content::RealLifeTest < ActiveSupport::TestCase
  setup { sync_rule_contexts! }

  test "topics: work share target is 0.30 and personal-life domains carry most of the weight" do
    topics = registry.topics
    assert_in_delta 0.30, topics.work_share_target, 0.001
    life = topics.domains.reject(&:work_related).sum(&:weight)
    assert_operator life / topics.domains.sum(&:weight), :>=, 0.45
    %w[familie_streit freunde party urlaub langeweile gefuehle nachbarn berlin koeln social_media].each do |id|
      assert topics.domain(id), "missing domain #{id}"
    end
  end

  test "regional words load, are tagged and are never dialect spellings" do
    r = Grammar::Regional.load
    assert_operator r.entries.size, :>=, 20
    assert r.entries.all? { |e| e.region.present? && e.meaning_de.present? && %w[informal neutral].include?(e.register) }
    assert_empty r.words.select { |w| Grammar::Regional::DIALECT_SPELLINGS.include?(w.downcase) }
    assert_equal "det", Grammar::Regional.dialect_spelling("Det ist jut").downcase
    assert_nil Grammar::Regional.dialect_spelling("Das ist gut")
  end

  test "the planner picks personal-life domains for most specs and informal frames get the informal register" do
    planner = Content::SpecPlanner.new
    specs = (1..30).flat_map { |i| planner.for_rc("ART.AKK.M.DEF", specs: 3, seed: i) }
    topics = registry.topics
    life = specs.count { |s| !topics.domain(s.domain)&.work_related }
    assert_operator life.fdiv(specs.size), :>=, 0.45
    assert specs.any? { |s| s.register == "informal" }
  end

  test "mock sentences from informal frames carry no dialect spelling" do
    gen = Content::Generators::Mock.new
    spec = Content::Spec.new(rc_codes: [ "ART.AKK.M.DEF" ], cefr: "A1", count: 8, seed: 3, register: "informal")
    cands = gen.generate(spec).candidates
    assert_operator cands.size, :>, 0
    cands.each { |c| assert_nil Grammar::Regional.dialect_spelling("#{c.sentence_before} #{c.sentence_after}") }
  end
end
