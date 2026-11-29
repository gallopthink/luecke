module Leaderboards
  # Boards from SQL aggregates over `points_events` / `points_event_topics` (docs/02-architecture.md 5.3, AC-50..56, 74).
  #
  #   Query.call(user:, scope: "global"|"topic"|"group", period: "week"|"all", topic: "dativ", group: FriendGroup|public_id,
  #              limit: 50, at: Time.current) -> Board
  #
  # Only users with a display name and more than 0 points in the scope/period appear. Order: points desc, then the time of
  # the user's last scoring event in that scope/period asc, then user id asc; ranks are competition ranks. The top-N cut is
  # made on that deterministic order, so users tied with the last visible row but ordered after it are not shown (their
  # rank appears in `me`). The list is cached 30 s per (scope, topic/group, period, week_key, limit); `me` never is.
  module Query
    Entry = Data.define(:rank, :user_id, :display_name, :points, :is_me, :achieved_at) do
      def to_h = { rank: rank, user_id: user_id, display_name: display_name, points: points, is_me: is_me, achieved_at: achieved_at&.utc&.iso8601 }
    end

    Board = Data.define(:scope, :period, :topic, :group_id, :week_key, :period_start, :period_end, :total_participants, :needs_display_name,
                        :generated_at, :entries, :me) do
      def to_h
        { scope: scope, period: period, topic: topic, group_id: group_id, week_key: week_key,
          period_start: period_start&.utc&.iso8601, period_end: period_end&.utc&.iso8601, total_participants: total_participants,
          needs_display_name: needs_display_name, generated_at: generated_at.utc.iso8601, entries: entries.map(&:to_h), me: me&.to_h }
      end
    end

    SCOPES = %w[global topic group].freeze
    PERIODS = %w[week all].freeze

    module_function

    def call(user:, scope: "global", period: "week", topic: nil, group: nil, limit: nil, at: Time.current, cache: Rails.cache,
             params: Learning::Config.params)
      scope = scope.to_s
      period = period.to_s
      validate!(scope, period, topic)
      group_record = resolve_group(user, group) if scope == "group"
      limit = (limit || params.leaderboards.top_n).to_i.clamp(1, 100)
      week_key = period == "week" ? Period.week_key(at) : nil
      slice = Slice.new(scope: scope, period: period, topic: topic, week_key: week_key, group: group_record,
                        hide_locked: params.leaderboards.hide_locked_names)

      cached = cache.fetch(cache_key(slice, limit), expires_in: params.leaderboards.cache_ttl_seconds.seconds) { top_rows(slice, limit) }
      build(user, slice, limit, fresh_for(user, slice, limit, cached), at)
    end

    Slice = Struct.new(:scope, :period, :topic, :week_key, :group, :hide_locked, keyword_init: true)

    def validate!(scope, period, topic)
      fields = {}
      fields[:scope] = [ "ist nicht gültig" ] unless SCOPES.include?(scope)
      fields[:period] = [ "ist nicht gültig" ] unless PERIODS.include?(period)
      fields[:topic] = [ "ist nicht gültig" ] if scope == "topic" && !RuleContext.where(grammar_topic: topic.to_s).exists?
      raise AppError.validation(fields) unless fields.empty?
    end

    # A group board is only visible to its members; everybody else (and unknown ids) gets 404 and no data (AC-54).
    def resolve_group(user, group)
      record = group.is_a?(FriendGroup) ? group : FriendGroup.find_by(public_id: group.to_s)
      raise AppError.new("not_found") unless record && record.archived_at.nil? && GroupMembership.exists?(friend_group_id: record.id, user_id: user.id)

      record
    end

    def cache_key(slice, limit)
      [ "lb", epoch, slice.scope, slice.topic || slice.group&.id, slice.period, slice.week_key, limit ].join(":")
    end

    # Bumped when a name is set or points are written, so the next board of this process is rebuilt at once instead of after the 30 s TTL
    # (N-1: a learner who had just named themselves saw an empty board). Other processes still wait for the TTL, but the viewer's own row
    # (`me`) is never cached and the page renders it even on an empty list.
    @epoch = 0
    EPOCH_LOCK = Mutex.new

    def epoch = @epoch

    def invalidate!
      EPOCH_LOCK.synchronize { @epoch += 1 }
    end

    # --- SQL -------------------------------------------------------------------------------------------------------

    # [{user_id, public_id, display_name, points, achieved_at}] ordered and cut at `limit`, plus the participant count.
    def top_rows(slice, limit)
      rows = aggregate(slice).limit(limit).map { |r| row(r) }
      { rows: rows, total: participant_count(slice) }
    end

    def row(record)
      { user_id: record.user_id.to_i, public_id: record.public_id, display_name: record.display_name, points: record.pts.to_i,
        achieved_at: parse_time(record.a) }
    end

    def parse_time(value)
      return value if value.nil? || value.respond_to?(:utc)

      Time.zone.parse(value.to_s)
    end

    # Grouped, ordered relation of named users with points in the slice. `p` = points, `a` = last scoring event.
    def aggregate(slice)
      base(slice).group("src.user_id", "users.display_name", "users.public_id")
                 .select("src.user_id AS user_id, users.public_id AS public_id, users.display_name AS display_name, SUM(src.points) AS pts, " \
                         "MAX(src.occurred_at) AS a")
                 .having("SUM(src.points) > 0")
                 .order(Arel.sql("pts DESC, a ASC, src.user_id ASC"))
    end

    def base(slice)
      rel = source(slice).from(source(slice).arel_table.alias("src")).joins("INNER JOIN users ON users.id = src.user_id")
                         .where.not(users: { display_name: nil }).where(users: { merged_into_id: nil })
      rel = rel.where(users: { name_locked: false }) if slice.hide_locked
      rel = rel.where("src.week_key = ?", slice.week_key) if slice.week_key
      rel = rel.where("src.grammar_topic = ?", slice.topic) if slice.scope == "topic"
      rel = rel.where("src.user_id IN (?)", GroupMembership.where(friend_group_id: slice.group.id).select(:user_id)) if slice.scope == "group"
      rel
    end

    def source(slice) = slice.scope == "topic" ? PointsEventTopic : PointsEvent

    def participant_count(slice)
      base(slice).group("src.user_id").having("SUM(src.points) > 0").pluck(Arel.sql("src.user_id")).size
    end

    # The viewer's row: totals via the same aggregate restricted to one user; rank = 1 + users with strictly more points.
    def my_row(user, slice)
      return nil if user.display_name.blank?

      mine = aggregate(slice).where("src.user_id = ?", user.id).first or return nil
      my = row(mine)
      ahead = base(slice).group("src.user_id").having("SUM(src.points) > ?", my[:points]).pluck(Arel.sql("src.user_id")).size
      my.merge(rank: ahead + 1)
    end

    # The cached list may be up to TTL old (another process wrote the points or the name). The viewer's own row is always read live and
    # replaces or joins the cached one, then the list is re-ordered, so naming yourself or scoring never waits for the TTL.
    def fresh_for(user, slice, limit, cached)
      mine = my_row(user, slice)
      known = cached[:rows].find { |r| r[:user_id] == user.id }
      return cached if known && mine && known[:points] == mine[:points] && known[:display_name] == mine[:display_name]
      return cached if known.nil? && mine.nil?

      rows = cached[:rows].reject { |r| r[:user_id] == user.id }
      rows << mine.slice(:user_id, :public_id, :display_name, :points, :achieved_at) if mine
      { rows: Ranker.order(rows).first(limit), total: participant_count(slice) }
    end

    def build(user, slice, limit, cached, at)
      ranked = Ranker.rank(cached[:rows])
      entries = ranked.map { |r| entry(r, user) }
      me = entries.find(&:is_me) || (mine = my_row(user, slice)) && entry(mine, user)
      start, finish = slice.week_key ? Period.bounds(slice.week_key) : [ nil, nil ]
      Board.new(scope: slice.scope, period: slice.period, topic: slice.scope == "topic" ? slice.topic : nil,
                group_id: slice.group&.public_id, week_key: slice.week_key, period_start: start, period_end: finish,
                total_participants: cached[:total], needs_display_name: user.display_name.blank?, generated_at: at,
                entries: entries.first(limit), me: me)
    end

    def entry(r, user)
      Entry.new(rank: r[:rank], user_id: r[:public_id], display_name: r[:display_name], points: r[:points],
                is_me: r[:user_id] == user.id, achieved_at: r[:achieved_at])
    end
  end
end
