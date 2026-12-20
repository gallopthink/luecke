require "test_helper"

# Repair (Learning::Repair): a stuck rule inside normal rounds, spaced over days, instead of a whole Turbo round (owner, 2026-12-19).
class Learning::RepairTest < ActiveSupport::TestCase
  R = Learning::Repair
  CODE = "PRON.REFL.DAT.2SG"

  setup { @user = User.create!(kind: "guest", last_seen_at: Time.current) }

  def round!(at)
    @user.learning_sessions.create!(status: "completed", size: 10, plan: { "slots" => [], "repair" => CODE }, started_at: at, completed_at: at)
  end

  test "first day: up to three rounds, then the days 1, 2, 4 apart" do
    day = Time.zone.parse("2026-12-19 10:00")
    assert R.due?(@user, CODE, day)
    3.times { |i| round!(day + i.hours) }
    refute R.due?(@user, CODE, day + 5.hours), "three rounds on the first day"
    assert R.due?(@user, CODE, day + 1.day)
    round!(day + 1.day)
    refute R.due?(@user, CODE, day + 1.day + 2.hours), "one round on a later day"
    refute R.due?(@user, CODE, day + 2.days), "two days after the second day"
    assert R.due?(@user, CODE, day + 3.days)
  end

  test "repair positions: the rule, the last one its look-alike; none outside" do
    plan = { repair: CODE, repair_contrast: "PRON.REFL.AKK.2SG" }
    assert_equal CODE, R.target_for(plan, 3)
    assert_equal "PRON.REFL.AKK.2SG", R.target_for(plan, 9)
    assert_nil R.target_for(plan, 4)
    assert_nil R.target_for({}, 3)
  end

  test "the cue comes from the rule card" do
    assert_match "Akkusativ", R.cue(CODE, cefr: "B1")
  end

  test "the cue screen comes before the first repair sentence, once, and again after a wrong repair answer" do
    session = @user.learning_sessions.create!(status: "in_progress", size: 10, plan: { "slots" => [], "repair" => CODE }, started_at: Time.current)
    rc = Struct.new(:code)
    item = Struct.new(:position, :served, :rule_context) { def status_served? = served }
    refute R.cue_due?(session, item.new(3, true, rc.new("ART.DAT.M.DEF"))), "not before a sentence of another rule"
    assert R.cue_due?(session, item.new(3, true, rc.new(CODE)))
    session.update!(plan: session.plan.merge("cues" => [ 3 ]))
    refute R.cue_due?(session, item.new(3, true, rc.new(CODE))), "once"
  end
end
