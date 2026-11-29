# AC-11 (first exercise of a new learner is A1) and AC-1 (chips not in answer order) over many new learners.
#   DATABASE_URL=sqlite3:storage/qa3.sqlite3 bin/rails runner script/qa/first_exercise.rb
require "json"
N = (ENV["N"] || 300).to_i
firsts = []; scram = { total: 0, same_order: 0, len1: 0 }
N.times do
  u = User.create!(kind: "guest", last_seen_at: Time.current)
  st = Learning::Play.start(u)
  e = st.item.exercise
  firsts << { cefr: e.cefr, tier: e.tier, rc: st.item.rule_context.code, slot: st.item.slot_kind }
  chips = e.chips; order = st.item.chip_order
  shown = order
  if chips.size < 2 then scram[:len1] += 1 else scram[:total] += 1; scram[:same_order] += 1 if shown == chips end
  # play out 2 more items for AC-1 sampling
  2.times do
    Learning::Play.answer(item: st.item, answer: e.answers.first, client_attempt_id: SecureRandom.uuid)
    nxt = Learning::Play.next_item(st.session)
    e2 = nxt.exercise; ch = e2.chips; sh = nxt.chip_order
    if ch.size < 2 then scram[:len1] += 1 else scram[:total] += 1; scram[:same_order] += 1 if sh == ch end
    st = Learning::Session::Started.new(session: st.session, item: nxt); e = e2
  end
end
puts JSON.pretty_generate(first_exercise_cefr: firsts.map { |f| f[:cefr] }.tally, first_tier: firsts.map { |f| f[:tier] }.tally, first_slot: firsts.map { |f| f[:slot] }.tally,
  first_rc_top: firsts.map { |f| f[:rc] }.tally.sort_by { |_, v| -v }.first(8).to_h, new_learners: N,
  scramble: scram.merge(pct_same_order: (100.0 * scram[:same_order] / [ scram[:total], 1 ].max).round(2)))
