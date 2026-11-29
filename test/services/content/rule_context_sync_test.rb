require "test_helper"

class Content::RuleContextSyncTest < ActiveSupport::TestCase
  test "mirrors every taxonomy rule-context and is idempotent" do
    first = Content::RuleContextSync.call
    assert_equal registry.taxonomy.rcs(active_only: false).size, RuleContext.count
    assert_equal 0, first.deactivated

    second = Content::RuleContextSync.call
    assert_equal 0, second.created
    assert_equal 0, second.updated
    assert_equal RuleContext.count, second.unchanged
  end

  test "fills rule, topic, band, parent, prerequisites, card and version" do
    sync_rule_contexts!
    rc = RuleContext.find_by!(code: "ART.DAT.M.DEF")
    tax = registry.taxonomy.rc("ART.DAT.M.DEF")
    assert_equal tax.rule, rc.rule_code
    assert_equal registry.taxonomy.rule(tax.rule).topic, rc.grammar_topic
    assert_equal RuleContext.points_band_for(tax.cefr), rc.points_band
    assert_equal tax.prerequisites, rc.prerequisites
    assert_equal registry.taxonomy.rule(tax.rule).rulecard, rc.rulecard_id
    assert_match(/\A1-\h{8}\z/, rc.taxonomy_version)
    assert_equal tax.attrs.to_h, rc.attrs["facet"]
  end

  test "corrects rows that drifted and deactivates rows the file no longer has" do
    sync_rule_contexts!
    RuleContext.find_by!(code: "ART.DAT.M.DEF").update!(cefr: "C1", points_band: 3)
    stale = RuleContext.create!(code: "OLD.GONE", rule_code: "ART.DAT", grammar_topic: "dativ", cefr: "A1", points_band: 1)
    res = Content::RuleContextSync.call
    assert_equal 1, res.updated
    assert_equal 1, res.deactivated
    assert_equal registry.taxonomy.rc("ART.DAT.M.DEF").cefr, RuleContext.find_by!(code: "ART.DAT.M.DEF").cefr
    assert_not stale.reload.active
  end
end
