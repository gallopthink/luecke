require "active_support/testing/time_helpers"
W = "ART.AKK.PL.DEF"
u = User.create!(kind: "guest", last_seen_at: Time.current); u.update!(level_estimate: "B1", attempts_count: 60)
now = Time.current
Learning::MasteryStore.write(u, RuleContext.find_by!(code: W).id, Learning::Mastery::State.new(succ: 0.5, fail: 7.0, n: 9, n_correct: 1, stability: 4.0, last_seen_at: now - 3600, due_at: now - 1800, recent: "00100", tier: 1, consecutive_correct: 0))
secure = RuleContext.where(active: true).where.not(code: W).order(:id).pluck(:id, :code).select { |_, c| c.start_with?("ART.") }.first(12)
secure.each { |id, _| Learning::MasteryStore.write(u, id, Learning::Mastery::State.new(succ: 12.0, fail: 1.0, n: 13, n_correct: 12, stability: 60.0, last_seen_at: now - 3600, due_at: now + 30 * 86_400, recent: "11111", tier: 3, consecutive_correct: 9)) }
2.times do |s|
st = Learning::Play.start(u, abandon_current: true); item = st.item
10.times do |i|
  ex = item.exercise
  ok = item.rule_context.code == W ? false : true
  typed = ok ? ex.answers.first : ex.answers.first + "x"
  res = Learning::Play.answer(item: item, answer: typed, client_attempt_id: SecureRandom.uuid)
  puts "#{s} #{i + 1} #{item.slot_kind} #{item.rule_context.code} tags=#{ex.exercise_rule_contexts.map { |e| e.rule_context.code }.join(',')} correct=#{res.attempt.correct}"
  break if i == 9
  item = Learning::Play.next_item(st.session)
end
w = Learning::MasteryStore.load(u.reload)[W]; puts "W state: succ=#{w.succ.round(2)} fail=#{w.fail.round(2)} n=#{w.n} tier=#{w.tier}"
est = Learning::StateLoader.call(u).estimator(Learning::Config.params); puts "effective W=#{est.effective(W, Time.current).round(3)} class=#{est.classify(W, Time.current)}"
end
