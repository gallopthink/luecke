namespace :pool do
  desc "Fill every rule-context with mock content up to PER_RC active items (default 40). Offline and deterministic; SEED=n varies it"
  task fill_mock: "grammar:seed" do
    filler = Content::MockFiller.new(per_rc: Integer(ENV.fetch("PER_RC", 40)), seed: Integer(ENV.fetch("SEED", 1)))
    codes = ENV["RC"].presence&.split(",")
    result = filler.call(rc_codes: codes, out: ENV["VERBOSE"] == "1" ? ->(l) { puts l } : nil)
    puts "mock: created #{result.created} in #{result.runs} runs; rejected #{result.rejected.to_h}"
    puts "mock: #{result.exhausted.size} rule-contexts below PER_RC (frame supply exhausted): #{result.exhausted.first(10).join(', ')}" if result.exhausted.any?
  end

  desc "Retire later rows that repeat the visible sentence text of an earlier one (keeps the seed, else the oldest)"
  task dedup_text: :environment do
    puts "retired #{Content::Pool.retire_duplicate_texts!} duplicate-text rows"
  end

  desc "Pool statistics"
  task stats: :environment do
    pp Content::Pool.stats
  end
end

namespace :content do
  desc "Plan (PLAN=1: print only) or run a top-up now. RC=code limits it to one rule-context. PROVIDER=mock|claude overrides the automatic choice"
  task topup: :environment do
    top_up = Content::TopUp.new
    provider = (ENV["PROVIDER"].presence || top_up.provider)&.to_sym
    abort "top-up disabled or no provider available (TOPUP_ENABLED, ANTHROPIC_API_KEY + LLM_PRICES, MOCK_FALLBACK)" unless provider
    if (code = ENV["RC"].presence)
      specs = top_up.plan_for(code, provider: provider)
      plan = Content::TopUp::Plan.new(specs: specs, exhausted: top_up.exhausted, low: { code => nil })
    else
      plan = top_up.plan(Time.current, provider: provider)
    end
    puts "provider #{provider}; #{plan.low.size} rule-contexts below the low-water mark; #{plan.specs.size} specs"
    puts "frames exhausted (linguist to-do, no money spent): #{plan.exhausted.join(', ')}" if plan.exhausted.any?
    next if ENV["PLAN"] == "1"

    runs = top_up.run(plan.specs, provider: provider)
    runs.each { |r| puts "#{r.rule_context&.code} #{r.status} generated #{r.generated} accepted #{r.accepted} #{r.rejection_reasons} cost #{r.cost_micros / 1_000_000.0} USD #{r.error}" }
  end

  desc "Reap generation runs whose reservation never settled"
  task reap: :environment do
    puts "reaped #{Content::Budget.reap!}"
  end
end

namespace :exercises do
  desc "Audit stored chips: determiner chip = nominative singular of the noun's gender, and equals the engine's chips"
  task audit_chips: :environment do
    bad = Content::ChipAudit.call
    puts "chip audit: #{Exercise.count} exercises, #{bad.size} problems"
    bad.first(20).each { |row| puts row.inspect }
    abort "chip audit failed" if bad.any?
  end
end

namespace :corpus do
  desc "Sort Tatoeba sentences into known (all capitalised words in our lexicon) and pending (staged for later indexing). TSV=/path/deu.tsv"
  task prepare: :environment do
    r = Content::Corpus::Importer.new.prepare(ENV.fetch("TSV"))
    puts "usable by surface #{r.total}; known #{r.known} -> data/corpus/known.tsv; pending #{r.pending} -> data/corpus/pending.tsv; #{r.unknown_words} unknown words -> data/corpus/unknown_words.tsv"
  end

  desc "Import known corpus sentences into the pool (source corpus). LIMIT=500 SEED=1"
  task import: "grammar:seed" do
    r = Content::Corpus::Importer.new.import!(limit: Integer(ENV.fetch("LIMIT", 500)), seed: Integer(ENV.fetch("SEED", 1)),
                                              out: ENV["VERBOSE"] == "1" ? ->(l) { puts l } : nil)
    puts "corpus: scanned #{r.scanned}, phrase hits #{r.hits}, created #{r.created}; rejected #{r.rejected.sort_by { |_, v| -v }.to_h}"
  end
end

namespace :corpus do
  desc "One step: unpack data/corpus/deu_sentences.tsv.bz2, sort known/pending, import up to LIMIT=20000 corpus items (about 30 minutes)"
  task setup: :environment do
    archive = Rails.root.join("data/corpus/deu_sentences.tsv.bz2")
    abort "put the Tatoeba export at #{archive}" unless archive.exist?
    tsv = Rails.root.join("tmp/deu.tsv")
    system("bunzip2 -c #{archive.to_s.shellescape} > #{tsv.to_s.shellescape}") or abort "bunzip2 failed"
    ENV["TSV"] = tsv.to_s
    Rake::Task["corpus:prepare"].invoke
    ENV["LIMIT"] ||= "20000"
    Rake::Task["corpus:import"].invoke
  end
end
