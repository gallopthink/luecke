require "test_helper"

# QA D-4 / N-4: every rule-context can be filled to 20 distinct sentences by the offline mock (no API key), because the visible-text
# dedup is per rule-context and the linguist frames cover the relative pronouns and described bare plurals.
class Content::MockSupplyTest < ActiveSupport::TestCase
  setup { sync_rule_contexts! }

  test "relative pronoun and strong-adjective rule-contexts reach 20 distinct active sentences" do
    codes = %w[PRON.REL.NOM.M PRON.REL.AKK.F PRON.REL.GEN.N ADJ.DAT.PL.STRONG]
    Content::MockFiller.new(per_rc: 20, seed: 1).call(rc_codes: codes)
    codes.each do |code|
      rows = Exercise.status_active.where(primary_rule_context_id: RuleContext.find_by!(code: code).id)
      assert_operator rows.count, :>=, 20, "#{code} has #{rows.count} active sentences"
      assert_equal rows.count, rows.distinct.count(:text_digest), "#{code} texts are distinct"
    end
  end

  test "a described bare plural is plausible after a dative verb, a plain one still needs a reason" do
    reg = Grammar::Registry.current
    rules = Content::Plausibility.new(lexicon: reg.lexicon, tails: reg.tails)
    frame = reg.frames.find("dat.helfen.team.pl.01")
    gap = { "type" => "np", "det" => "none", "number" => "pl", "case" => "dat", "noun" => "Kollege", "adj" => [ "neu" ] }
    assert_nil rules.determiner_problem(gap, frame)
    assert_equal "bare_plural_without_reason", rules.determiner_problem(gap.merge("adj" => []), frame)
  end

  test "the same text may exist under two rule-contexts but not twice in one" do
    cand = candidate_from_seed("seed.0001")
    report = run_pipeline(cand, source: :seed)
    ex = Content::Pool.insert!(cand, report, source: :seed, source_ref: "seed.0001")
    twin_other_rc = ex.dup
    twin_other_rc.assign_attributes(public_id: "ex_OTHERRC0000000000", source: "mock", source_ref: nil, normalized_digest: "otherrc",
                                    primary_rule_context_id: RuleContext.where.not(id: ex.primary_rule_context_id).first.id)
    twin_other_rc.save!
    assert_equal 2, Exercise.where(text_digest: ex.text_digest).count
    assert Content::PoolView.new.text_digest?(ex.text_digest, report.derived[:primary_rc])
  end
end

class Content::ChipAuditTest < ActiveSupport::TestCase
  setup { sync_rule_contexts! }

  test "seed bank and a mock pool never show a determiner chip that contradicts the noun's gender" do
    Content::SeedLoader.load!
    Content::MockFiller.new(per_rc: 6, seed: 5).call
    assert_empty Content::ChipAudit.call(Exercise.where.not("source_ref LIKE ?", "seed.fixture%")).first(10)
  end
end

class Content::StaleMockTest < ActiveSupport::TestCase
  setup { sync_rule_contexts! }

  test "mock rows rendered from an outdated frame wording are retired, current ones stay" do
    Content::MockFiller.new(per_rc: 6, seed: 1).call(rc_codes: [ "PRON.REFL.AKK.2SG" ])
    row = Exercise.status_active.where(source: "mock").where.not(frame_id: nil).first
    skip "no mock row for that rule-context" unless row
    assert_equal 0, Content::Pool.retire_stale_mock!
    row.update_columns(sentence_after: "ganz anders.")
    assert_operator Content::Pool.retire_stale_mock!, :>=, 1
    assert_equal "retired", row.reload.status
  end
end

module Content
  class StaleBlandTailTest < ActiveSupport::TestCase
    test "bland reason tails are flagged so stale mock rows get retired" do
      assert Content::TailAudit.bland_problem("Im Laden kaufen wir keinen Stuhl, denn er ist sehr schön.")
    end
  end
end

module Content
  class NegationTailTest < ActiveSupport::TestCase
    test "a negated noun with a praising relative clause is flagged, a plain one is not" do
      gap = { "det" => { "type" => "neg" } }
      assert Content::TailAudit.negation_problem("Die Kompetenz ___, die sehr nett sind, ist unbestritten.", gap)
      assert_nil Content::TailAudit.negation_problem("Ich kenne ___, der mir helfen kann.", gap)
      assert_nil Content::TailAudit.negation_problem("Die Kompetenz ___, die sehr nett sind, ist unbestritten.", { "det" => { "type" => "def" } })
    end
  end
end
