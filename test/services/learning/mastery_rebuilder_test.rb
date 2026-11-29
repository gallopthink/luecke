require "test_helper"

class Learning::MasteryRebuilderTest < ActiveSupport::TestCase
  include LearningFactory

  setup do
    isolate_rule_contexts!
    @rcs = %w[A.B.1 A.B.2].each_with_index.map { |c, i| create_rc(c, rule: "A.B", position: i + 1) }
    @rcs.each { |rc| create_exercises(rc, count: 30, frames: 14) }
    Learning::CatalogCache.reset!
    @user = User.create!(public_id: "usr_REBUILD000000001", kind: "guest", role: "user")
    @t0 = Time.utc(2026, 3, 2, 10)
  end

  def play(rounds)
    grader = FakeGrader.new
    rng = Random.new(5)
    rounds.times do |r|
      now = @t0 + r.days
      started = Learning::Session.start(@user, abandon_current: true, now: now)
      item = started.item
      loop do
        res = Learning::Session.submit(item: item, answer: rng.rand < 0.6 ? item.exercise.answers.first : "x", client_attempt_id: SecureRandom.uuid,
                                       grader: grader, now: now)
        break if res.session_complete

        item = Learning::Session.next_item(started.session, now: now)
      end
    end
  end

  test "rebuilding from attempts reproduces the incremental cache and is idempotent" do
    play(3)
    before = UserMastery.where(user: @user).order(:rule_context_id).map { |m| [ m.rule_context_id, m.evidence_succ.round(9), m.evidence_fail.round(9), m.stability_days.round(9), m.current_tier, m.recent_results ] }
    assert_predicate before, :any?
    2.times do
      Learning::MasteryRebuilder.call(@user)
      after = UserMastery.where(user: @user).order(:rule_context_id).map { |m| [ m.rule_context_id, m.evidence_succ.round(9), m.evidence_fail.round(9), m.stability_days.round(9), m.current_tier, m.recent_results ] }
      assert_equal before, after
    end
  end

  test "excluded attempts are left out of the rebuild" do
    play(1)
    Attempt.where(user: @user).update_all(counts_for_mastery: false)
    Learning::MasteryRebuilder.call(@user)
    assert_equal 0, UserMastery.where(user: @user).count
  end
end
