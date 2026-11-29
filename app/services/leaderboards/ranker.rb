module Leaderboards
  # Ordering and competition ranking of board rows (AC-56). Pure: rows are hashes with :user_id, :points, :achieved_at.
  #   order: points desc, achieved_at asc (who reached the total first wins), user_id asc
  #   rank : 1 + number of rows with strictly more points (ties share a rank: 1, 2, 2, 4)
  module Ranker
    module_function

    def order(rows)
      rows.sort_by { |r| [ -r[:points], r[:achieved_at].to_f, r[:user_id] ] }
    end

    def rank(rows)
      sorted = order(rows)
      sorted.each_with_index.map do |row, i|
        rank = i.zero? || sorted[i - 1][:points] != row[:points] ? i + 1 : nil
        [ row, rank ]
      end.then do |pairs|
        last = nil
        pairs.map { |row, r| last = r || last; row.merge(rank: last) }
      end
    end
  end
end
