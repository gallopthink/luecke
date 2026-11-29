# Round 2: D-13 note probe and naturalness sample of 40 mock sentences (seed 7).
puts "== D-13"
e = Exercise.where(status: "active").joins(exercise_rule_contexts: :rule_context).where(rule_contexts: { code: "ADJ.DAT.M.WEAK" }).first
if e
  toks = e.answers.first.split
  wrong = toks.map { |t| t == toks[-2] ? t.sub(/en\z/, "e") : t }.join(" ")
  r = Content::Exercises.check(e, wrong, learner_level: "B1")
  puts "#{e.sentence_before} ___ #{e.sentence_after} | typed #{wrong} | expected #{e.answers.first}"
  puts "NOTE: #{r.note.respond_to?(:text) ? r.note.text : r.note}"
end
puts "== mock sample"
srand(7)
mock = Exercise.where(status: "active", source: "mock").to_a
by_rc = mock.group_by { |x| x.exercise_rule_contexts.first&.rule_context&.code }
picks = by_rc.keys.shuffle(random: Random.new(7)).first(40).map { |k| by_rc[k].sample(random: Random.new(7)) }
picks.each_with_index { |x, i| puts "#{i + 1}. [#{x.public_id} #{x.cefr} #{x.domain}] #{x.sentence_before} #{x.answers.first} #{x.sentence_after}".squeeze(" ") }
puts "mock total #{mock.size}"
