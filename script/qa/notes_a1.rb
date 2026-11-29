# AC-30 / AC-31 / AC-28: German notes for A1 learners over many deliberate wrong answers; template fallback speed.
require "json"; require "benchmark"
words = Grammar::A1Words.load
ex = Exercise.where(status: "active", cefr: "A1").includes(:exercise_rule_contexts).to_a
arts = %w[der die das den dem des ein eine einen einem einer]
viol = Hash.new(0); total = 0; with_note = 0; bad_ex = []; sample = []; times = []; empty = 0
ex.each do |e|
  toks = e.answers.first.split
  variants = []
  variants << ([ (arts - [ toks[0] ]).sample(random: Random.new(e.id)) ] + toks[1..]).join(" ") if arts.include?(toks[0])
  variants << (toks[0..-2] + [ toks[-1] + "n" ]).join(" ")
  variants << (toks[0..-2] + [ toks[-1][0..-2] ]).join(" ") if toks[-1].size > 3
  variants << toks[1..].join(" ") if toks.size > 1
  variants << toks.reverse.join(" ") if toks.size > 1
  variants << "zzz"
  variants.uniq.each do |v|
    next if e.answers.include?(v)
    r = nil; times << Benchmark.realtime { r = Content::Exercises.check(e, v, learner_level: "A1") }
    next unless r && !r.correct? && r.note
    total += 1
    text = r.note.respond_to?(:text) ? r.note.text : (r.note.is_a?(Hash) ? (r.note[:text] || r.note["text"]) : r.note.to_s)
    if text.to_s.strip.empty? then empty += 1; next end
    with_note += 1
    vi = words.violations(text.to_s)
    unless vi[:unknown_words].empty? && vi[:too_long].empty?
      vi[:unknown_words].each { |w| viol[w] += 1 }
      bad_ex << { id: e.public_id, typed: v, note: text, v: vi } if bad_ex.size < 15
    end
    sample << { id: e.public_id, rc: e.exercise_rule_contexts.first&.rule_context&.code, typed: v, expected: e.answers.first, note: text } if sample.size < 12 && rand < 0.05
  end
end
puts JSON.pretty_generate(a1_exercises: ex.size, wrong_answers_checked: total, with_note: with_note, empty_notes: empty, notes_with_violations: bad_ex.size >= 15 ? "15+ (capped list)" : bad_ex.size,
  violating_words_top: viol.sort_by { |_, v| -v }.first(25).to_h, violation_total_hits: viol.values.sum,
  bad_examples: bad_ex.first(8), check_ms: { mean: (times.sum / times.size * 1000).round(2), max: (times.max * 1000).round(1), p95: (times.sort[(times.size * 0.95).to_i] * 1000).round(2) }, sample: sample.first(6))
