require "test_helper"

class Accounts::MergeGuestTest < ActiveSupport::TestCase
  setup do
    @guest = users(:guest_progress)
    @mara = users(:mara)
  end

  def merge(guest: @guest, account: @mara, **args) = Accounts::MergeGuest.call(guest: guest, account: account, **args)

  test "moves attempts, sessions, points and recomputes totals: A = A + G (AC-42)" do
    summary = merge
    assert summary.merged
    refute summary.already
    assert_equal 3, summary.attempts
    assert_equal 2, summary.points
    assert_equal 1, summary.sessions

    @mara.reload
    assert_equal 7, @mara.attempts_count
    assert_equal 5, @mara.correct_count
    assert_equal 5, @mara.points_total
    assert_equal 7, Attempt.where(user_id: @mara.id).count
    assert_equal 0, Attempt.where(user_id: @guest.id).count
    assert_equal 5, PointsEvent.where(user_id: @mara.id).sum(:points)
    assert_equal 5, PointsEventTopic.where(user_id: @mara.id).sum(:points)
    assert_equal 2, LearningSession.where(user_id: @mara.id).count
    assert_equal 7, SessionItem.where(user_id: @mara.id).count
  end

  test "points keep their original week and time, so weekly boards stay truthful" do
    event = points_events(:g1)
    original = event.week_key
    assert_equal Leaderboards::Period.week_key(event.occurred_at), original
    merge
    assert_equal original, event.reload.week_key
    assert_equal @mara.id, event.user_id
  end

  test "retires the guest: merged_into set, tokens revoked, counters zeroed, user_merges row written" do
    merge
    @guest.reload
    assert_equal @mara.id, @guest.merged_into_id
    assert @guest.guest?
    assert auth_tokens(:guest_progress).reload.revoked?
    assert_equal 0, @guest.attempts_count
    assert_equal 0, @guest.points_total
    record = UserMerge.find_by!(source_user_id: @guest.id)
    assert_equal @mara.id, record.target_user_id
    assert_equal 3, record.stats["attempts"]
  end

  test "idempotent: a second run is a no-op that returns the stored summary" do
    first = merge
    snapshot = [ Attempt.count, PointsEvent.count, @mara.reload.points_total, UserMerge.count ]
    second = merge
    assert_equal snapshot, [ Attempt.count, PointsEvent.count, @mara.reload.points_total, UserMerge.count ]
    refute second.merged
    assert second.already
    assert_equal first.attempts, second.attempts
    assert_equal first.points, second.points
  end

  test "masteries of the guest are dropped and the rebuild runs for the union of rule contexts" do
    seen = nil
    rebuilder = ->(user, rc_ids:) { seen = [ user, rc_ids.sort ]; rc_ids.size }
    Learning::MasteryRebuilder.stub :call, rebuilder do
      assert_equal 2, merge.rule_contexts_rebuilt
    end
    assert_equal @mara, seen.first
    assert_equal [ rule_contexts(:art_akk_m_def).id, rule_contexts(:art_dat_m_def).id ].sort, seen.last
    assert_equal 0, UserMastery.where(user_id: @guest.id).count
    assert_equal 2, UserMastery.where(user_id: @mara.id).count, "the account's own rows stay for the rebuild to rewrite"
  end

  test "colliding client_attempt_ids keep the account's attempt and drop the guest's with its points" do
    clash = attempts(:g1)
    clash.update_columns(client_attempt_id: attempts(:m1).client_attempt_id)
    merge
    assert_nil Attempt.find_by(id: clash.id), "guest's duplicate removed"
    assert_nil PointsEvent.find_by(attempt_id: clash.id)
    assert_equal 6, Attempt.where(user_id: @mara.id).count
    assert_equal 4, @mara.reload.points_total, "3 + g2's 1; g1's point was the duplicate"
    assert_equal "replaced", session_items(:gi_1).reload.status
    assert_equal 1, UserMerge.find_by!(source_user_id: @guest.id).stats["dropped_duplicates"]
  end

  test "both sides have an open round: the account's is kept, the guest's is abandoned (attempts stay)" do
    mara_open = LearningSession.create!(user: @mara, status: "in_progress", size: 10)
    guest_open = LearningSession.create!(user: @guest, status: "in_progress", size: 10)
    merge
    assert mara_open.reload.in_progress?
    assert guest_open.reload.abandoned?
    assert_equal @mara.id, guest_open.user_id
    assert_equal 1, LearningSession.where(user_id: @mara.id, status: "in_progress").count
  end

  test "only the guest has an open round: it moves over so the learner continues" do
    guest_open = LearningSession.create!(user: @guest, status: "in_progress", size: 10)
    merge
    assert guest_open.reload.in_progress?
    assert_equal @mara.id, guest_open.user_id
  end

  test "group memberships: duplicates dropped, others reassigned, owned groups transferred" do
    other = FriendGroup.create!(name: "Gastgruppe", invite_code: FriendGroup.generate_invite_code, owner: @guest)
    GroupMembership.create!(friend_group: other, user: @guest, role: "owner", joined_at: Time.current)
    merge
    assert_equal 0, GroupMembership.where(user_id: @guest.id).count
    assert_equal 1, GroupMembership.where(friend_group_id: friend_groups(:kurs_b1).id, user_id: @mara.id).count
    assert_equal @mara.id, other.reload.owner_id
    assert_equal "owner", GroupMembership.find_by!(friend_group: other, user: @mara).role
  end

  test "error reports are reassigned, repeats merge into the account's report" do
    ErrorReport.create!(kind: "sentence", exercise: exercises(:dat_1), user: @guest, category: "ambiguous", reporter_kind: "guest")
    ErrorReport.create!(kind: "sentence", exercise: exercises(:dat_2), user: @guest, category: "other", reporter_kind: "guest")
    mine = ErrorReport.create!(kind: "sentence", exercise: exercises(:dat_1), user: @mara, category: "ambiguous", reporter_kind: "registered")
    merge
    assert_equal 2, ErrorReport.where(user_id: @mara.id).count
    assert_equal 0, ErrorReport.where(user_id: @guest.id).count
    assert_equal 2, mine.reload.times_reported
  end

  test "display name: the account keeps its own" do
    merge
    assert_equal "Mara", @mara.reload.display_name
    assert_nil @guest.reload.display_name, "a retired guest releases its name"
  end

  test "display name: an unnamed account inherits the guest's name without tripping the unique key" do
    tom = users(:tom)
    merge(account: tom)
    assert_equal "Gast Eins", tom.reload.display_name
    assert_equal "gast eins", tom.display_name_key
    assert_nil @guest.reload.display_name
  end

  test "level estimate keeps the higher level and placement date the earlier one" do
    @guest.update!(level_estimate: "B1", placement_completed_at: 3.days.ago)
    @mara.update!(level_estimate: "A2", placement_completed_at: 1.day.ago)
    merge
    @mara.reload
    assert_equal "B1", @mara.level_estimate
    assert_in_delta 3.days.ago.to_f, @mara.placement_completed_at.to_f, 5
  end

  test "an account without progress receives everything (silent-merge case)" do
    tom = users(:tom)
    merge(account: tom)
    assert_equal 3, tom.reload.attempts_count
    assert_equal 2, tom.points_total
  end

  test "refuses invalid pairs with a validation error" do
    [ [ @mara, @mara ], [ users(:tom), @mara ], [ @guest, users(:guest_new) ] ].each do |guest, account|
      error = assert_raises(AppError) { merge(guest: guest, account: account) }
      assert_equal "validation_failed", error.code, "#{guest.kind}->#{account.kind}"
    end
  end

  test "a failure halfway rolls everything back" do
    boom = ->(*) { raise "boom" }
    Learning::MasteryRebuilder.stub :call, boom do
      assert_raises(RuntimeError) { merge }
    end
    assert_equal 3, Attempt.where(user_id: @guest.id).count
    assert_equal 4, Attempt.where(user_id: @mara.id).count
    assert_equal 0, UserMerge.count
    refute auth_tokens(:guest_progress).reload.revoked?
  end

  test "property: merging random guests into random accounts equals one user holding all attempts" do
    rng = Random.new(42)
    5.times do
      account = create_registered
      guest = create_guest
      expected_attempts = 0
      expected_points = 0
      [ account, guest ].each do |user|
        rng.rand(0..4).times do
          ok = rng.rand < 0.6
          pts = ok ? 1 : 0
          create_attempt(user, exercise: [ exercises(:dat_1), exercises(:dat_2), exercises(:akk_1) ].sample(random: rng), correct: ok, points: pts)
          expected_attempts += 1
          expected_points += pts
        end
      end
      merge(guest: guest, account: account)
      account.reload
      assert_equal expected_attempts, account.attempts_count
      assert_equal expected_attempts, Attempt.where(user_id: account.id).count
      assert_equal expected_points, account.points_total
      assert_equal expected_points, PointsEvent.where(user_id: account.id).sum(:points)
      again = merge(guest: guest, account: account)
      assert again.already, "second run is a no-op"
      assert_equal expected_points, account.reload.points_total
    end
  end
end
