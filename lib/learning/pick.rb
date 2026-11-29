module Learning
  # Result of choosing one exercise. `slot_kind` is the kind actually served (a frontier slot with no frontier RC
  # degrades to drill); `fallback` is nil, :neighbour, :least_recent or :any; `relaxed` lists the variety filters that
  # had to be relaxed and `cause` says why (:supply -> request a top-up, :frame_exhausted -> linguist to-do, no top-up).
  Pick = Data.define(:rc_code, :candidate, :slot_kind, :planned_kind, :fallback, :relaxed, :cause) do
    def tier = candidate.tier

    def exercise_id = candidate.id
  end
end
