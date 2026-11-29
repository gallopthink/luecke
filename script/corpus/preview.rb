# bin/rails runner script/corpus/preview.rb /path/deu.tsv [N] [seed] -- first look only: counts and samples, nothing is stored
path, n, seed = ARGV[0], (ARGV[1] || 20000).to_i, (ARGV[2] || 1).to_i
t0 = Time.now
ex = Content::Corpus::Extractor.new
puts "index built in #{(Time.now - t0).round(1)}s: nouns #{ex.noun_forms.size} forms, dets #{ex.det_forms.size}, adjs #{ex.adj_forms.size}"
ok_caps = %w[Sie Ihnen Ihr Ihre Ihrem Ihren Ihrer Ihres Ich]
lines = File.foreach(path).map { |l| l.chomp.split("\t")[2] }.compact
rng = Random.new(seed)
cands = lines.select do |s|
  toks = s.split
  next false unless (5..14).cover?(toks.size) && s =~ /[.!?]\z/ && s !~ /[0-9"„“«»()]/ && s !~ /\b(Tom|Maria|Mary|John|Boston|Marika|Mujo)\b/
  toks.each_with_index.all? do |t, i|
    w = t.gsub(/[.,;:!?]/, "")
    w !~ /\A\p{Lu}/ || i.zero? || ex.noun_forms.key?(w) || ok_caps.include?(w)
  end
end
puts "corpus #{lines.size}; passes surface filters #{cands.size}"
sample = cands.shuffle(random: rng).first(n)
hits = []
sample.each { |s| ex.extract(s).each { |h| hits << h } }
puts "scanned #{sample.size} sentences in #{(Time.now - t0).round(1)}s -> #{hits.size} phrase hits"
puts "by trigger: " + hits.group_by { |h| h.trigger["kind"] + ":" + h.trigger["id"] }.transform_values(&:size).sort_by { |_, v| -v }.first(12).inspect
puts "by case: " + hits.group_by { |h| h.gap["case"] }.transform_values(&:size).inspect
hits.shuffle(random: rng).first(45).each { |h| puts "#{h.before} [#{h.surface}] #{h.after}   | #{h.gap["case"]} #{h.gap["number"]} | #{h.why} #{h.trigger["id"]}" }
