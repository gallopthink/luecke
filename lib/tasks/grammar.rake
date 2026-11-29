namespace :grammar do
  desc "Load every file in data/grammar and run the cross-reference and coverage checks (exit 1 on errors)"
  task check: :environment do
    report = Grammar::Check.run
    report.info.each { |l| puts "info:    #{l}" }
    report.warnings.each { |l| puts "warning: #{l}" }
    report.errors.each { |l| puts "ERROR:   #{l}" }
    puts "grammar:check #{report.ok? ? 'ok' : 'FAILED'} (#{report.errors.size} errors, #{report.warnings.size} warnings)"
    exit(1) unless report.ok?
  end

  desc "Mirror data/grammar/taxonomy.yaml into the rule_contexts table"
  task sync: :environment do
    puts "rule_contexts: #{Content::RuleContextSync.call.to_h}"
  end

  desc "Sync rule-contexts, then import the seed sentences into the exercises pool (idempotent; STRICT=1 fails on rejected seeds)"
  task seed: :sync do
    Rake::Task["exercises:rechip"].invoke
    result = Content::SeedLoader.load!
    puts "seeds: #{result.to_h}"
    result.failed.each { |f| puts "  not loaded #{f[:id]}: #{f[:reason]} #{f[:details]}" }
    exit(1) if ENV["STRICT"] == "1" && !result.ok?
    # Real sentences for the personal and reflexive pronoun rule-contexts (first run: a few minutes, afterwards a no-op).
    unless ENV["SKIP_CORPUS_PRONOUNS"] == "1"
      meta = ActiveRecord::Base.connection_pool.internal_metadata
      files = %w[lib/content/corpus/pronoun_extractor.rb lib/content/corpus/importer.rb data/corpus/known.tsv].map { |f| Rails.root.join(f) }.select(&:exist?)
      digest = Digest::SHA256.hexdigest(files.map { |f| "#{f}:#{File.size(f)}:#{f.to_s.end_with?('.rb') ? File.read(f) : ''}" }.join("\0"))
      if meta[:lucke_corpus_pronouns] != digest
        started = Time.now
        bar = lambda do |done, total, scanned|
          width = 30
          filled = total.zero? ? width : (width * done / total)
          line = format("corpus pronouns [%s%s] %3d%%  %d/%d sentences  %ds", "#" * filled, "." * (width - filled), total.zero? ? 100 : 100 * done / total, done, total, Time.now - started)
          if $stdout.tty? then print("\r#{line}") else puts(line) if (scanned % 20_000).zero? end
          $stdout.flush
        end
        puts "corpus pronouns: first run, importing real sentences (a few minutes, only once)"
        imported = Content::Corpus::Importer.new.import_pronouns!(per_cell: 60, progress: bar)
        puts if $stdout.tty?
        puts "corpus pronouns: scanned #{imported.scanned}, created #{imported.created}, rejected #{imported.rejected.sum { |_, v| v }}"
        meta[:lucke_corpus_pronouns] = digest
      end
    end
  end
end

namespace :exercises do
  desc "Recompute the chips of all stored exercises from the inflector (idempotent; chips = nominative singular determiner of the noun's gender)"
  task rechip: :environment do
    puts "rechip: #{Content::Rechip.call.to_h}"
  end
end
