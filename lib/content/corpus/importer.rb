
module Content
  module Corpus
    # Tatoeba pipeline in two steps (source: https://tatoeba.org, CC BY 2.0 FR, attribution on /quellen).
    #
    #   prepare(tsv)  sorts every sentence into KNOWN (all capitalised words are nouns of our lexicon) or PENDING (at least one
    #                 unknown capitalised word). Pending sentences and a frequency list of the unknown words are written to
    #                 data/corpus/ for later lexicon work; nothing is lost.
    #   import!(...)  runs known sentences through Extractor -> number-cue derivation -> Validators::Pipeline -> Pool (source "corpus").
    class Importer
      DIR = Rails.root.join("data/corpus")
      OK_CAPS = %w[Sie Ihnen Ihr Ihre Ihrem Ihren Ihrer Ihres Ich].freeze
      NAME_BLOCK = /\b(Tom|Maria|Mary|John|Boston|Marika|Mujo)\b/
      Prepared = Struct.new(:total, :known, :pending, :unknown_words, keyword_init: true)

      def initialize(registry: Grammar::Registry.current, dir: DIR)
        @reg = registry
        @dir = Pathname(dir)
        @extractor = Extractor.new(registry: registry)
      end

      def surface_ok?(s)
        toks = s.split
        (5..14).cover?(toks.size) && s.match?(/[.!]\z/) && !s.match?(/[0-9"„“«»()]/) && !s.match?(NAME_BLOCK)
      end

      # -> array of unknown capitalised words ([] when every one is known)
      def unknown_caps(s)
        s.split.each_with_index.filter_map do |t, i|
          w = t.gsub(/[.,;:!?]/, "")
          next unless w.match?(/\A\p{Lu}/)
          next if OK_CAPS.include?(w) || @extractor.noun_forms.key?(w)
          next if i.zero? # sentence-initial words are capitalised anyway

          w
        end
      end

      # The lines holding a preferred word (any of its noun forms, else the word itself), each word at most per_word lines, the words
      # with the fewest lines first.
      def preferred_lines(lines, prefer, per_word)
        forms = Hash.new { |h, k| h[k] = [] }
        prefer.each { |w| forms[w] << w }
        @extractor.noun_forms.each { |form, ids| ids.each { |id| forms[form] << id if prefer.include?(id) } }
        # verbs, adjectives, adverbs come inflected ("überprüfen" -> "überprüft", "national" -> "nationale"): their stem, at least 4 letters
        stems = prefer.reject { |w| w.match?(/\A[[:upper:]]/) }.to_h { |w| [ w, w.downcase.sub(/(en|n|e)\z/, "") ] }.select { |_, st| st.size >= 4 }
        by_stem = stems.group_by { |_, st| st[0, 4] }
        by_word = Hash.new { |h, k| h[k] = [] }
        lines.each do |l|
          l.split("\t", 2).last.to_s.scan(/[[:alpha:]]+/).uniq.each do |t|
            forms[t].each { |w| by_word[w] << l } if forms.key?(t)
            low = t.downcase
            by_stem.fetch(low[0, 4], []).each { |w, st| by_word[w] << l if low.start_with?(st) && low.size <= st.size + 4 }
          end
        end
        by_word.sort_by { |_, ls| ls.size }.flat_map { |_, ls| ls.first(per_word) }.uniq
      end

      def prepare(tsv_path)
        FileUtils.mkdir_p(@dir)
        counts = Hash.new(0)
        total = known = pending = 0
        File.open(@dir.join("known.tsv"), "w") do |kf|
          File.open(@dir.join("pending.tsv"), "w") do |pf|
            File.foreach(tsv_path) do |line|
              id, _lang, text = line.chomp.split("\t")
              next unless text && surface_ok?(text)

              total += 1
              unk = unknown_caps(text)
              if unk.empty?
                known += 1
                kf.puts [ id, text ].join("\t")
              else
                pending += 1
                unk.each { |w| counts[w] += 1 }
                pf.puts [ id, text, unk.join(",") ].join("\t")
              end
            end
          end
        end
        File.open(@dir.join("unknown_words.tsv"), "w") { |f| counts.sort_by { |w, n| [ -n, w ] }.each { |w, n| f.puts "#{w}\t#{n}" } }
        Prepared.new(total: total, known: known, pending: pending, unknown_words: counts.size)
      end

      Result = Struct.new(:scanned, :hits, :created, :rejected, keyword_init: true)

      # Import up to LIMIT items from known.tsv. Idempotent: (source "corpus", source_ref "tatoeba:<id>:<n>").
      # prefer: words (lemmas) whose sentences come first, at most per_word sentences each, rarest first (FrequentWordsImportJob);
      # with prefer only those lines are read
      def import!(limit: 500, seed: 1, out: nil, only: nil, prefer: nil, per_word: 8)
        res = Result.new(scanned: 0, hits: 0, created: 0, rejected: Hash.new(0))
        existing = ::Exercise.where(source: "corpus").pluck(:source_ref).to_set
        lines = File.readlines(@dir.join("known.tsv"), chomp: true).shuffle(random: Random.new(seed))
        if prefer
          seen_ids = existing.to_set { |r| r.to_s.split(":")[1] }
          lines = preferred_lines(lines.reject { |l| seen_ids.include?(l.split("\t", 2).first) }, prefer, per_word)
        end
        view = Content::PoolView.new
        lines.each do |l|
          break if res.created >= limit

          id, text = l.split("\t")
          res.scanned += 1
          next if text.match?(/[[:alpha:]]['’]/) # elisions ("schmier' Honig") are dialect/colloquial spelling, not Hochdeutsch
          @extractor.extract(text).each_with_index do |hit, n|
            next if only && !only.call(hit)

            res.hits += 1
            ref = "tatoeba:#{id}:#{n}"
            next if existing.include?(ref)

            cand = candidate_for(hit, id)
            unless cand
              res.rejected["no_number_cue"] += 1
              next
            end
            ctx = Validators::Context.new(registry: @reg, source: :corpus, view: view)
            report = Validators::Pipeline.run(cand, ctx)
            unless report.ok?
              res.rejected[report.reason.to_s] += 1
              next
            end
            if report.derived[:primary_rc].nil?
              res.rejected["no_rule_context"] += 1
              out&.call("NO-RC #{cand.sentence_with_gap} #{cand.trigger} #{cand.gap}")
              next
            end
            begin
              Pool.insert!(cand, report, source: :corpus, source_ref: ref, spec: { "tatoeba" => id }, unverified: true,
                           extra_results: { "verified" => false, "source" => "corpus", "license" => "CC BY 2.0 FR", "tatoeba_id" => id })
              res.created += 1
              existing << ref
              out&.call("#{cand.sentence_with_gap}  -> #{report.derived[:answers].first}")
            rescue Pool::Duplicate
              res.rejected["duplicate"] += 1
            end
            break if res.created >= limit
          end
        end
        res
      end

      # Real sentences for the personal-pronoun rule-contexts: up to `per_cell` per (case, person), picked at random from known.tsv. Idempotent
      # (source_ref "tatoeba:<id>:p"), counts what is stored already and stops as soon as every cell is full.
      def import_pronouns!(per_cell: 60, seed: 1, out: nil, progress: nil)
        res = Result.new(scanned: 0, hits: 0, created: 0, rejected: Hash.new(0))
        path = @dir.join("known.tsv")
        return res unless path.exist?

        existing = ::Exercise.where(source: "corpus").where("source_ref LIKE ?", "tatoeba:%:p").pluck(:source_ref).to_set
        full = Hash.new(0)
        ::Exercise.where(source: "corpus", status: ::Content::PoolView::LIVE).where("source_ref LIKE ?", "tatoeba:%:p").pluck(:gap).each { |g| full[[ g["pron_type"], g["case"], g["person"] ]] += 1 }
        return res if pronoun_cells.all? { |cell| full[cell] >= per_cell } # nothing to do: no need to build the extractor

        extractor = PronounExtractor.new(registry: @reg)
        view = Content::PoolView.new
        cells = pronoun_cells
        total = cells.size * per_cell
        File.readlines(path, chomp: true).shuffle(random: Random.new(seed)).each do |l|
          break if cells.all? { |cell| full[cell] >= per_cell }

          id, text = l.split("\t")
          res.scanned += 1
          progress&.call(cells.sum { |c| [ full[c], per_cell ].min }, total, res.scanned) if (res.scanned % 500).zero?
          next if text.match?(/[[:alpha:]]['’]/) || !surface_ok?(text)

          extractor.extract(text).each do |hit|
            res.hits += 1
            cell = [ hit.gap["pron_type"], hit.gap["case"], hit.gap["person"] ]
            next if full[cell] >= per_cell

            ref = "tatoeba:#{id}:p"
            next if existing.include?(ref)

            cand = pronoun_candidate(hit, id)
            report = Validators::Pipeline.run(cand, Validators::Context.new(registry: @reg, source: :corpus, view: view))
            unless report.ok?
              res.rejected[report.reason.to_s] += 1
              next
            end
            if report.derived[:primary_rc].nil?
              res.rejected["no_rule_context"] += 1
              next
            end
            begin
              Pool.insert!(cand, report, source: :corpus, source_ref: ref, spec: { "tatoeba" => id }, unverified: true,
                           extra_results: { "verified" => false, "source" => "corpus", "license" => "CC BY 2.0 FR", "tatoeba_id" => id })
              res.created += 1
              full[cell] += 1
              existing << ref
              out&.call("#{cand.sentence_with_gap}  -> #{report.derived[:answers].first}")
            rescue Pool::Duplicate
              res.rejected["duplicate"] += 1
            end
          end
        end
        progress&.call(total, total, res.scanned)
        res
      end

      # (case, person) cells the pronoun import fills
      def pronoun_cells
        personal = PronounExtractor::FORMS.values.flat_map { |person, cases| cases.map { |k| [ "personal", k, person ] } } + [ %w[personal dat formal] ]
        reflexive = PronounExtractor::REFL_FORM.flat_map { |person, by| by.keys.map { |k| [ "reflexive", k, person ] } }
        personal + reflexive
      end

      private

      LEVEL = %w[A1 A2 B1 B2 C1 C2].freeze

      def candidate_for(hit, id)
        gap = hit.gap
        noun = @reg.lexicon.noun(gap["noun"]) or return nil
        sentence = "#{hit.before} ___ #{hit.after}".squeeze(" ").gsub(/\s+([.,!?;:])/, '\1').strip
        gender = gap["number"] == "pl" ? "pl" : noun.gender
        an = NumberCue.default.analyze(sentence, case: gap["case"], gender: gender)
        return nil unless an.problems.empty? && an.admitted.include?(gap["number"])

        kind, text, forces = an.cues.first || [ "label", nil, gap["number"] ]
        adjs = Array(gap["adj"]).filter_map { |a| @reg.lexicon.adjective(a) }
        levels = [ noun.cefr, *adjs.map(&:cefr) ]
        levels << "B1" if sentence.split.size > 11
        cefr = levels.max_by { |c| LEVEL.index(c) || 0 }
        Candidate.new(sentence_before: hit.before, sentence_after: hit.after, gap: gap, trigger: hit.trigger.merge("text_de" => trigger_text(hit)),
                      lemmas: [ noun.id, *Array(gap["adj"]) ], frame_id: nil, number_cue: { "kind" => kind, "text" => text, "forces" => forces }.compact,
                      cefr: cefr, domain: nil, register: "neutral", source_meta: { "tatoeba" => id })
      end

      def pronoun_candidate(hit, id)
        words = "#{hit.before} #{hit.after}".split.size + 1
        Candidate.new(sentence_before: hit.before, sentence_after: hit.after, gap: hit.gap, trigger: hit.trigger, lemmas: [], frame_id: nil,
                      cefr: words <= 8 ? "A2" : "B1", domain: nil, register: "neutral", source_meta: { "tatoeba" => id })
      end

      def trigger_text(hit)
        case hit.trigger["kind"]
        when "verb" then hit.trigger["text_de"]
        when "prep" then "Nach „#{hit.trigger['id']}“ steht #{{ 'akk' => 'der Akkusativ', 'dat' => 'der Dativ', 'gen' => 'der Genitiv' }[hit.gap['case']]}."
        else construction_text(hit)
        end
      end

      SUBJECT_TEXT = "Das Subjekt (wer oder was tut etwas?) steht im Nominativ.".freeze

      def construction_text(hit)
        case hit.trigger["id"].to_s
        when /genitivattribut/ then Importer.genitive_text(hit.before)
        when /subjekt/ then SUBJECT_TEXT
        end
      end

      # The noun the genitive belongs to is the word before it ("die Hälfte ___"). The text names that noun and asks the learner's question;
      # it never talks about "die Lücke" (the explanation is about German, not about the exercise) and never says "wessen" (die Hälfte,
      # das Ende, die Nähe belong to nobody).
      def self.genitive_text(before)
        head = before.to_s.split.last.to_s.delete(".,;:!?")
        return nil unless head.match?(/\A\p{Lu}/) # only a noun takes a genitive attribute

        Content::GenitiveReason.text(head)
      end
    end
  end
end
