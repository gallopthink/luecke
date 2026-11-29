module Leaderboards
  # ISO weeks in Europe/Berlin (AC-51): the week key is written at insert time, so the weekly reset needs no job.
  module Period
    ZONE = "Europe/Berlin".freeze

    module_function

    # "2026-W42": ISO week-year and week of the Berlin local date (so 2024-12-30 is "2025-W01").
    def week_key(time = Time.current)
      date = time.in_time_zone(ZONE).to_date
      format("%<year>04d-W%<week>02d", year: date.cwyear, week: date.cweek)
    end

    def current(at = Time.current) = week_key(at)

    # [start, end) of the week as UTC times (Monday 00:00 Berlin to next Monday 00:00 Berlin).
    def bounds(key)
      match = /\A(\d{4})-W(\d{2})\z/.match(key) or raise ArgumentError, "bad week key #{key.inspect}"
      monday = Date.commercial(match[1].to_i, match[2].to_i, 1)
      zone = ActiveSupport::TimeZone[ZONE]
      [ zone.local(monday.year, monday.month, monday.day).utc, zone.local((monday + 7).year, (monday + 7).month, (monday + 7).day).utc ]
    end
  end
end
