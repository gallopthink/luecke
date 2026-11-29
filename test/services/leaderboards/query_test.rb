require "test_helper"

class Leaderboards::QueryTest < ActiveSupport::TestCase
  AT = Time.utc(2026, 10, 14, 12) # Wednesday, ISO week 2026-W42

  setup do
    PointsEventTopic.delete_all
    PointsEvent.delete_all
    @seq = 100_000
    @users = %w[a b c d].each_with_index.to_h do |n, i|
      [ n, User.create!(public_id: "usr_LBTEST#{n.upcase}0000000", kind: "registered", role: "user", display_name: "Name #{n}", display_name_key: "name #{n}") ]
    end
    @cache = ActiveSupport::Cache::MemoryStore.new
  end

  def score(user, points, at: AT, topic: "dativ")
    @seq += 1
    wk = Leaderboards::Period.week_key(at)
    ActiveRecord::Base.connection.disable_referential_integrity do
      PointsEvent.insert_all!([ { user_id: user.id, attempt_id: @seq, points: points, base_points: points, band: 1, week_key: wk, occurred_at: at,
                                  created_at: at, updated_at: at } ])
      ev = PointsEvent.find_by!(attempt_id: @seq)
      PointsEventTopic.insert_all!([ { points_event_id: ev.id, user_id: user.id, grammar_topic: topic, points: points, week_key: wk, occurred_at: at,
                                       created_at: at, updated_at: at } ])
    end
  end

  def board(user, **opts) = Leaderboards::Query.call(user: user, at: AT, cache: @cache, **opts)

  # N-1: a learner with points who names themselves must show up at once, not after the 30 s cache.
  test "setting a display name invalidates the cached board" do
    newcomer = User.create!(public_id: "usr_LBTESTNEW00000000", kind: "guest", role: "user")
    score(newcomer, 4, at: AT)
    assert_empty board(newcomer, period: "all").entries
    Accounts::DisplayName.set(newcomer, "Neuling")
    after = board(newcomer, period: "all")
    assert_equal [ "Neuling" ], after.entries.map(&:display_name)
    assert after.me.is_me
  end

  test "new points show up in the cached board at once" do
    score(@users["a"], 2, at: AT)
    assert_equal [ 2 ], board(@users["a"], period: "all").entries.map(&:points)
    score(@users["a"], 3, at: AT)
    Leaderboards::Query.invalidate!
    assert_equal [ 5 ], board(@users["a"], period: "all").entries.map(&:points)
  end

  # The cached list may come from another process and be up to 30 s old: the viewer's own row is always live and re-ranked.
  test "the viewer's own row is fresh even when the cached list is stale (no invalidation, no TTL wait)" do
    score(@users["a"], 5, at: AT)
    score(@users["b"], 3, at: AT)
    assert_equal [ 5, 3 ], board(@users["a"], period: "all").entries.map(&:points)
    score(@users["b"], 4, at: AT + 1) # b overtakes a; nobody invalidates the cache
    fresh = board(@users["b"], period: "all")
    assert_equal [ "Name b", "Name a" ], fresh.entries.map(&:display_name)
    assert_equal [ 7, 5 ], fresh.entries.map(&:points)
    assert_equal [ 1, 2 ], fresh.entries.map(&:rank)
    assert_equal 7, fresh.me.points
    assert_equal 1, fresh.me.rank
  end

  test "a user who first appears after the list was cached is added to it for themselves" do
    score(@users["a"], 5, at: AT)
    board(@users["a"], period: "all")
    score(@users["c"], 6, at: AT)
    mine = board(@users["c"], period: "all")
    assert_equal [ "Name c", "Name a" ], mine.entries.map(&:display_name)
    assert_equal 2, mine.total_participants
    assert mine.entries.first.is_me
  end

  test "a user who lost their name leaves the cached list for themselves" do
    score(@users["a"], 5, at: AT)
    score(@users["b"], 3, at: AT)
    board(@users["a"], period: "all")
    @users["a"].update_columns(display_name: nil, display_name_key: nil)
    mine = board(@users["a"], period: "all")
    assert_equal [ "Name b" ], mine.entries.map(&:display_name)
    assert_nil mine.me
    assert_equal 1, mine.total_participants
  end

  test "ranks by points with competition ranking and earlier achievement first among ties" do
    score(@users["a"], 5, at: AT)
    score(@users["b"], 5, at: AT - 1.hour)
    score(@users["c"], 3)
    b = board(@users["a"], period: "all")
    assert_equal %w[b a c], b.entries.map { |e| e.display_name.split.last }
    assert_equal [ 1, 1, 3 ], b.entries.map(&:rank)
    assert_equal 3, b.total_participants
    assert b.me.is_me
  end

  test "users without a display name or without points are hidden, needs_display_name is set" do
    anon = User.create!(public_id: "usr_LBANON0000000001", kind: "guest", role: "user")
    score(anon, 9)
    score(@users["a"], 1)
    b = board(anon)
    assert b.needs_display_name
    assert_equal [ "Name a" ], b.entries.map(&:display_name)
    assert_nil b.me
  end

  test "weekly board only counts the current Berlin ISO week" do
    score(@users["a"], 4, at: AT - 8.days)
    score(@users["b"], 2)
    assert_equal [ "Name b" ], board(@users["a"], period: "week").entries.map(&:display_name)
    assert_equal %w[Name\ a Name\ b], board(@users["a"], period: "all").entries.map(&:display_name)
  end

  test "week rolls over at Monday 00:00 Berlin" do
    sunday = Time.utc(2026, 10, 18, 21, 59)
    monday = Time.utc(2026, 10, 18, 22, 0)
    assert_equal "2026-W42", Leaderboards::Period.week_key(sunday)
    assert_equal "2026-W43", Leaderboards::Period.week_key(monday)
    assert_equal "2026-W53", Leaderboards::Period.week_key(Time.utc(2026, 12, 31, 12))
    assert_equal "2025-W01", Leaderboards::Period.week_key(Time.utc(2024, 12, 30, 12))
  end

  test "topic board counts only that topic" do
    score(@users["a"], 3, topic: "dativ")
    score(@users["b"], 7, topic: "akkusativ")
    RuleContext.where(grammar_topic: "dativ").exists? || skip("no dativ topic fixture")
    assert_equal [ "Name a" ], board(@users["a"], scope: "topic", topic: "dativ", period: "all").entries.map(&:display_name)
  end

  test "group board is member-only and counts only members" do
    score(@users["a"], 3)
    score(@users["b"], 7)
    score(@users["c"], 9)
    group = Groups::Create.call(user: @users["a"], name: "Runde", at: AT)
    Groups::Join.call(user: @users["b"], code: group.invite_code, at: AT)
    b = board(@users["a"], scope: "group", group: group, period: "all")
    assert_equal [ "Name b", "Name a" ], b.entries.map(&:display_name)
    err = assert_raises(AppError) { board(@users["c"], scope: "group", group: group, period: "all") }
    assert_equal "not_found", err.code
  end

  test "top-N cut keeps the deterministic order and me shows the real rank" do
    4.times { |i| score(@users.values[i], 10 - i) }
    b = board(@users["d"], period: "all", limit: 2)
    assert_equal 2, b.entries.size
    assert_equal 4, b.me.rank
  end

  test "ranker matches a brute force ranking" do
    rows = [ 5, 5, 4, 4, 4, 1 ].each_with_index.map { |p, i| { user_id: i, points: p, achieved_at: AT + i, public_id: "u#{i}", display_name: "n#{i}" } }
    ranked = Leaderboards::Ranker.rank(rows)
    expected = rows.map { |r| 1 + rows.count { |o| o[:points] > r[:points] } }
    assert_equal expected, ranked.map { |r| r[:rank] }
  end
end
