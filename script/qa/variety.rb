# QA variety/adaptivity study through the REAL selector (Learning::Session/Selector). Run on a scratch DB copy:
#   DATABASE_URL=sqlite3:storage/qa3.sqlite3 bin/rails runner script/qa/variety.rb > variety.json
# Part A: 200 serves pinned to one RC (AC-19..21 style variety). Part B: learner with an engineered weak RC, 20 sessions (AC-15/16/20).
# Part C: placement for a fast and a slow learner (AC-11/12).
require "json"
require "active_support/testing/time_helpers"
include ActiveSupport::Testing::TimeHelpers
RC_A = ENV.fetch("RC_A", "ART.DAT.F.DEF")
out = {}
def new_user(level: nil, attempts: 0)
  u = User.create!(kind: "guest", last_seen_at: Time.current)
  u.update!(level_estimate: level, attempts_count: attempts, placement_completed_at: (attempts >= 20 ? Time.current : nil)) if level || attempts.positive?
  u
end
def ex_row(item)
  e = item.exercise
  { id: e.id, rc: item.rule_context.code, rcs: e.exercise_rule_contexts.map { |x| x.rule_context.code }, kind: item.slot_kind, pos: item.position, tier: e.tier, cefr: e.cefr,
    frame: e.frame_id, noun: e.head_lemma, domain: e.domain, register: e.register, text: "#{e.sentence_before} ___ #{e.sentence_after}".squeeze(" "), answer: e.answers.first, source: e.source }
end
def gaps(list)
  pos = Hash.new { |h, k| h[k] = [] }
  list.each_with_index { |k, i| pos[k] << i }
  d = pos.values.flat_map { |p| p.each_cons(2).map { |a, b| b - a } }
  { distinct: pos.size, repeats: d.size, min_gap: d.min, mean_gap: d.empty? ? nil : (d.sum.to_f / d.size).round(1), max_occurrences: pos.values.map(&:size).max }
end
def share(list) = list.tally.sort_by { |_, v| -v }.to_h.transform_values { |v| (v.to_f / list.size).round(3) }
def answer_item(item, correct)
  ex = item.exercise
  typed = ex.answers.first
  unless correct
    toks = typed.split
    slots = ex.exercise_rule_contexts.find { |e| e.rule_context_id == item.rule_context_id }&.slots
    idx = Array(slots).first || (toks.size - 1)
    toks[[ idx, toks.size - 1 ].min] += "x" # error placed in the slot the target rule-context is attached to
    typed = toks.join(" ")
  end
  Learning::Play.answer(item: item, answer: typed, client_attempt_id: SecureRandom.uuid)
end
def play_session(user, rng, p_for)
  started = Learning::Play.start(user, abandon_current: true)
  session = started.session; item = started.item; rows = []
  loop do
    rows << ex_row(item)
    ok = rng.rand < p_for.call(item)
    answer_item(item, ok)
    break if session.reload.answered_count >= session.size
    item = Learning::Play.next_item(session)
  end
  user.reload
  rows
end

# ---------------- Part A: pinned RC, 20 sessions x 10
rng = Random.new(7)
ua = new_user(level: "B1", attempts: 40)
rowsA = []
20.times do |s|
  now = Time.current
  session = LearningSession.create!(user: ua, status: "in_progress", size: 10, plan: { "slots" => Array.new(10, "drill"), "focus" => [ RC_A ], "eff0" => {} }, started_at: now, last_activity_at: now)
  10.times do |i|
    probe = Learning::Selector.pick(user: ua, session: session, slot_kind: "drill", position: i + 1, target_rc: RC_A)
    item = Learning::Session.bind(session, i + 1, "drill", RC_A, at: Time.current, params: Learning::Config.params, pool: Learning::ActiveRecordPool.new)
    rowsA << ex_row(item).merge(session: s, relaxed: probe.relaxed.map(&:to_s), cause: probe.cause.to_s, fallback: probe.fallback.to_s)
    answer_item(item, rng.rand < 0.6)
  end
  session.reload.update!(status: "completed", completed_at: Time.current)
end
texts = rowsA.map { |r| r[:text] + "|" + r[:answer] }
out[:A] = {
  rc: RC_A, served: rowsA.size, distinct_sentences: rowsA.map { |r| r[:text] }.uniq.size, distinct_exercise_ids: rowsA.map { |r| r[:id] }.uniq.size,
  distinct_frames: rowsA.map { |r| r[:frame] }.uniq.size, distinct_nouns: rowsA.map { |r| r[:noun] }.uniq.size,
  domain_share: share(rowsA.map { |r| r[:domain] }), register_share: share(rowsA.map { |r| r[:register] }), tier_share: share(rowsA.map { |r| r[:tier] }), cefr_share: share(rowsA.map { |r| r[:cefr] }),
  work_share: (rowsA.count { |r| r[:domain].to_s.start_with?("arbeit") }.to_f / rowsA.size).round(3),
  source_share: share(rowsA.map { |r| r[:source] }),
  sentence_gaps: gaps(rowsA.map { |r| r[:text] }), frame_gaps: gaps(rowsA.map { |r| r[:frame] }), noun_gaps: gaps(rowsA.map { |r| r[:noun] }), exercise_gaps: gaps(rowsA.map { |r| r[:id] }),
  pool_size_for_rc: Exercise.joins(:exercise_rule_contexts).where(status: "active", exercise_rule_contexts: { rule_context_id: RuleContext.find_by!(code: RC_A).id, role: "primary" }).count,
  pool_frames_for_rc: Exercise.joins(:exercise_rule_contexts).where(status: "active", exercise_rule_contexts: { rule_context_id: RuleContext.find_by!(code: RC_A).id, role: "primary" }).distinct.count(:frame_id),
  pool_nouns_for_rc: Exercise.joins(:exercise_rule_contexts).where(status: "active", exercise_rule_contexts: { rule_context_id: RuleContext.find_by!(code: RC_A).id, role: "primary" }).distinct.count(:head_lemma),
  sample: rowsA.first(12).map { |r| "#{r[:text]} => #{r[:answer]} [#{r[:frame]} #{r[:domain]} #{r[:register]} t#{r[:tier]}]" }
}
# AC-21 check: frame not repeated within W=min(15,F-1) exercises of that RC; noun not within 10
w = Learning::FrameCoverage.shipped.window(RC_A) || 15
viol_f = 0; viol_n = 0
rowsA.each_with_index do |r, i|
  viol_f += 1 if rowsA[[ 0, i - w ].max...i].any? { |x| x[:frame] == r[:frame] }
  viol_n += 1 if rowsA[[ 0, i - 10 ].max...i].any? { |x| x[:noun] == r[:noun] }
end
# skeleton = first three words of the sentence (what a learner perceives as 'the same sentence')
skel = rowsA.map { |r| r[:text].split.first(3).join(' ') + '|' + r[:answer].split.last }
out[:A][:skeleton_gaps] = gaps(rowsA.map { |r| r[:text].split.first(3).join(' ') })
out[:A][:same_text_diff_answer] = rowsA.group_by { |r| r[:text] }.select { |_, v| v.map { |x| x[:answer] }.uniq.size > 1 }.map { |t, v| [ t, v.map { |x| x[:answer] } ] }
out[:A][:relaxations] = rowsA.flat_map { |r| r[:relaxed] }.tally; out[:A][:cause] = rowsA.map { |r| r[:cause] }.tally; out[:A][:fallback] = rowsA.map { |r| r[:fallback] }.tally
unexplained_f = 0; unexplained_n = 0; viol_rows = []
rowsA.each_with_index do |r, i|
  f_v = rowsA[[ 0, i - w ].max...i].any? { |x| x[:frame] == r[:frame] }
  n_v = rowsA[[ 0, i - 10 ].max...i].any? { |x| x[:noun] == r[:noun] }
  unexplained_f += 1 if f_v && !(r[:relaxed] & %w[b_window b_session]).any?
  unexplained_n += 1 if n_v && !(r[:relaxed] & %w[c]).any?
  viol_rows << { i: i, frame: r[:frame], noun: r[:noun], relaxed: r[:relaxed], fallback: r[:fallback], f_v: f_v, n_v: n_v } if (f_v || n_v) && viol_rows.size < 12
end
f50 = 0; n50 = 0
rowsA.first(50).each_with_index { |r, i| f50 += 1 if rowsA[[ 0, i - w ].max...i].any? { |x| x[:frame] == r[:frame] }; n50 += 1 if rowsA[[ 0, i - 10 ].max...i].any? { |x| x[:noun] == r[:noun] } }
out[:A][:first50] = { frame_window_violations: f50, noun_window_violations: n50, neighbour_fallback_items: rowsA.first(50).count { |r| r[:fallback] == "neighbour" }, primary_tagged_items: rowsA.first(50).count { |r| r[:rcs].first == RC_A || r[:rc] == RC_A && r[:rcs].include?(RC_A) } }
out[:A][:unexplained] = { frame_viol_without_relaxation_flag: unexplained_f, noun_viol_without_relaxation_flag: unexplained_n, examples: viol_rows }
out[:A][:AC21] = { window_W: w, frames_band: Learning::FrameCoverage.shipped.frames(RC_A), frame_violations: viol_f, noun_violations_in_10: viol_n }
# AC-19: no sentence ID twice within last 50, none again while unseen remain
ids = rowsA.map { |r| r[:id] }
out[:A][:AC19] = { repeat_within_50: ids.each_with_index.count { |id, i| ids[[ 0, i - 50 ].max...i].include?(id) }, repeats_total: ids.size - ids.uniq.size }

if ENV['PARTS'] == 'A'
  puts JSON.pretty_generate(out)
  exit
end
# ---------------- Part B: engineered weak RC, 20 sessions
W = ENV.fetch("RC_W", "ART.AKK.PL.DEF")
def seeded_user(w)
  ub = new_user(level: "B1", attempts: 60)
  secure = RuleContext.where(active: true).where.not(code: w).order(:id).pluck(:id, :code).select { |_, c| c.start_with?("ART.") }.first(12)
  now = Time.current
  Learning::MasteryStore.write(ub, RuleContext.find_by!(code: w).id, Learning::Mastery::State.new(succ: 0.5, fail: 7.0, n: 9, n_correct: 1, stability: 4.0, last_seen_at: now - 3600, due_at: now - 1800, recent: "00100", tier: 1, consecutive_correct: 0))
  secure.each { |id, _| Learning::MasteryStore.write(ub, id, Learning::Mastery::State.new(succ: 12.0, fail: 1.0, n: 13, n_correct: 12, stability: 60.0, last_seen_at: now - 3600, due_at: now + 30 * 86_400, recent: "11111", tier: 3, consecutive_correct: 9)) }
  [ ub, secure.size ]
end
def study_b(label, p_w:, gap_days:, seed:)
  rng = Random.new(seed); ub, nsec = seeded_user(W)
  p_for = ->(item) { item.rule_context.code == W ? p_w : 0.9 }
  base = Time.current; sess = []
  20.times do |s|
    travel_to(base + (s * gap_days).days) { sess << play_session(ub, rng, p_for) }
  end
  tagged = ->(r) { r[:rcs].include?(W) }
  per = sess.map { |rows| { w_primary: rows.count { |r| r[:rc] == W }, w_any: rows.count(&tagged), kinds: rows.map { |r| r[:kind] }.tally } }
  allr = sess.flatten
  res = { label: label, p_correct_on_W: p_w, gap_days: gap_days, other_secure_rcs: nsec,
    per_session_w_primary: per.map { |x| x[:w_primary] }, per_session_w_any: per.map { |x| x[:w_any] },
    first_session_w_primary: per.first[:w_primary], first_session_w_any: per.first[:w_any],
    sessions_ge5_primary_of_20: per.count { |x| x[:w_primary] >= 5 }, sessions_ge5_any_of_20: per.count { |x| x[:w_any] >= 5 },
    share_w_primary: (per.sum { |x| x[:w_primary] }.to_f / 200).round(3), share_w_any: (per.sum { |x| x[:w_any] }.to_f / 200).round(3),
    mix_shares: allr.map { |r| r[:kind] }.tally.transform_values { |v| (v / allr.size.to_f).round(3) },
    sessions_with_frontier: per.count { |x| x[:kinds]["frontier"].to_i >= 1 }, max_review_in_session: per.map { |x| x[:kinds]["review"].to_i }.max,
    final_w: Learning::MasteryStore.load(ub.reload)[W]&.then { |st| { succ: st.succ.round(2), fail: st.fail.round(2), tier: st.tier } } }
  ac20 = []
  sess.each_with_index do |rows, si|
    rows.group_by { |r| r[:rc] }.each do |rc, rs|
      next if rs.size < 4
      k = rs.size
      ac20 << { session: si + 1, rc: rc, k: k, frames_distinct: rs.map { |r| r[:frame] }.uniq.size == k,
                noun_window5: rs.each_index.none? { |i| rs[[ 0, i - 4 ].max...i].any? { |x| x[:noun] == rs[i][:noun] } },
                topics_ge_min: rs.map { |r| r[:domain] }.uniq.size >= [ k, 3 ].min, registers_ge2: k < 6 || rs.map { |r| r[:register] }.uniq.size >= 2 }
    end
  end
  res[:AC20] = { groups_k_ge4: ac20.size, all_ok: ac20.count { |x| x.values_at(:frames_distinct, :noun_window5, :topics_ge_min, :registers_ge2).all? }, failures: ac20.reject { |x| x.values_at(:frames_distinct, :noun_window5, :topics_ge_min, :registers_ge2).all? }.first(8) }
  ids = allr.map { |r| r[:id] }
  res[:AC19] = { served: ids.size, repeats_within_50: ids.each_with_index.count { |id, i| ids[[ 0, i - 50 ].max...i].include?(id) }, repeats_total: ids.size - ids.uniq.size }
  res[:work_share] = (allr.count { |r| r[:domain].to_s.start_with?("arbeit") }.to_f / allr.size).round(3)
  res[:domain_share_top5] = share(allr.map { |r| r[:domain] }).first(5).to_h
  res[:distinct_sentences] = allr.map { |r| r[:text] }.uniq.size; res[:served] = allr.size
  res
end
out[:B] = { weak_rc: W,
  literal_ac15_16: study_b("W always wrong, others 90%, one session per day", p_w: 0.0, gap_days: 1, seed: 11),
  realistic_25pct: study_b("W 25% correct, one session per day", p_w: 0.25, gap_days: 1, seed: 12),
  same_day_cramming: study_b("W 25% correct, back-to-back sessions (no day gap)", p_w: 0.25, gap_days: 0, seed: 13) }

# ---------------- Part C: placement
def placement_run(label, p, seed)
  rng = Random.new(seed); u = new_user
  traj = []; rows = []; started = Learning::Play.start(u); session = started.session; item = started.item
  25.times do |i|
    r = ex_row(item); rows << r
    answer_item(item, rng.rand < p.call(item))
    u.reload; traj << { n: i + 1, cefr: r[:cefr], rc: r[:rc], level_estimate: u.level_estimate, public: u.public_level_estimate }
    if session.reload.answered_count >= session.size
      session = Learning::Play.start(u).session
      item = Learning::Play.next_item(session)
    else
      item = Learning::Play.next_item(session)
    end
  end
  first20 = rows.first(20)
  { first_exercise_cefr: rows.first[:cefr], trajectory: traj.values_at(0, 4, 9, 14, 19, 24), levels_first20: first20.map { |r| r[:cefr] }.tally, distinct_rcs_first20: first20.map { |r| r[:rc] }.uniq.size,
    distinct_cefr_first20: first20.map { |r| r[:cefr] }.uniq.size, public_level_at_20: traj[19][:public], estimate_at_25: traj[24][:level_estimate] }
end
cefr_idx = { "A1" => 0, "A2" => 1, "B1" => 2, "B2" => 3, "C1" => 4 }
out[:C] = {
  fast: placement_run("fast", ->(_) { 1.0 }, 1),
  slow: placement_run("slow", ->(item) { cefr_idx[item.exercise.cefr] >= 1 ? 0.15 : 0.7 }, 2),
  medium_B1: placement_run("b1", ->(item) { cefr_idx[item.exercise.cefr] <= 2 ? 0.9 : 0.25 }, 3)
}
puts JSON.pretty_generate(out)
