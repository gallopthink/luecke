module Content
  module Corpus
    # Preposition exercises from real Tatoeba sentences (data/prep_corpus.tsv, built by script/grammar/prep_corpus.py with spaCy tags;
    # owner, 2026-12-17). The gap is the preposition and the phrase after it exactly as in the sentence ("auf den Bus", "am Montag"):
    # the phrase is given as chips, choosing the preposition is the task (rule-contexts PREP.*). Same validators as every corpus sentence
    # (source "corpus", CC BY 2.0 FR, attribution on /quellen). Idempotent: source_ref "tatoeba:<id>:pp".
    class PrepImporter
      FILE = Rails.root.join("data/prep_corpus.tsv")
      CEFR = { "ort_wo" => "A1", "ort_wohin" => "A1", "zeit_punkt" => "A1", "ort_woher" => "A2", "zeit_dauer" => "A2", "verb_akk" => "A2",
               "verb_dat" => "A2", "da" => "B1", "fest_akk" => "A2", "fest_dat" => "A2", "fest_gen" => "B1" }.freeze
      FEST_CASE = { "fest_akk" => "Akkusativ", "fest_dat" => "Dativ", "fest_gen" => "Genitiv" }.freeze
      # data/prep_corpus_fest.tsv (script/grammar/prep_corpus_fest.py): fixed-case prepositions and the rarer two-way ones (owner,
      # 2026-12-20: "why am I not seeing more exotic prepositions")
      FEST_FILE = Rails.root.join("data/prep_corpus_fest.tsv")
      WHY = {
        "ort_wo" => ->(a) { PrepWhy.place("ort_wo", a) },
        "ort_wohin" => ->(a) { PrepWhy.place("ort_wohin", a) },
        "ort_woher" => ->(a) { PrepWhy.place("ort_woher", a) },
        "zeit_punkt" => ->(a) { "Zeitpunkt: „#{a}“ (am Tag, im Monat, um die Uhrzeit, zu einem Fest)." },
        "zeit_dauer" => ->(a) { "Zeitraum: „#{a}“ (seit: dauert noch an; vor: schon vorbei; in: kommt noch; für: geplante Dauer)." },
        "verb_akk" => ->(a) { "Das Verb (oder Adjektiv) hat eine feste Präposition mit Akkusativ: „#{a}“." },
        "verb_dat" => ->(a) { "Das Verb (oder Adjektiv) hat eine feste Präposition mit Dativ: „#{a}“." },
        "da" => ->(a) { PrepImporter.pronominal_why(a) },
        "fest_akk" => ->(a) { PrepImporter.fixed_why("fest_akk", a) },
        "fest_dat" => ->(a) { PrepImporter.fixed_why("fest_dat", a) },
        "fest_gen" => ->(a) { PrepImporter.fixed_why("fest_gen", a) }
      }.freeze
      Result = OrderImporter::Result

      # darüber = über + das (a thing): "über es" does not exist; worüber = the question about it (owner, 2026-12-18: the old text was
      # not understandable)
      # The preposition decides the case, nothing else: not the meaning, not the verb (owner, 2026-12-20: "the meaning doesn't determine
      # the case"). Example first, then the rule.
      def self.fixed_why(kind, answer)
        prep = answer.to_s.split.first.to_s.downcase
        prep = { "zum" => "zu", "zur" => "zu", "beim" => "bei", "vom" => "von" }.fetch(prep, prep)
        "„#{answer}“: Nach „#{prep}“ steht immer #{FEST_CASE.fetch(kind)}. Das entscheidet nur die Präposition, nicht das Verb und nicht die Bedeutung."
      end

      def self.pronominal_why(word)
        prep = word.sub(/\A(da|wo)r?/, "")
        if word.start_with?("wo")
          "„#{word}“ fragt nach einer Sache: „#{prep}“ + was? (nicht „#{prep} was“). Die Präposition „#{prep}“ gehört hier zum Verb oder Adjektiv."
        else
          "„#{word}“ = „#{prep}“ + eine Sache, die schon genannt ist (nicht „#{prep} es“ oder „#{prep} das“). Die Präposition „#{prep}“ gehört hier zum Verb oder Adjektiv."
        end
      end

      def initialize(registry: Grammar::Registry.current, file: FILE)
        @reg = registry
        @file = Pathname(file)
      end

      # "um drei die Toilette", "auf der dem Hotel": the gap runs over two phrases (a time and an object, or a parse slip), nobody can
      # guess it (owner, 2026-12-20: "Wer hat heute Nacht ___ aufgesucht?" with "um drei die Toilette")
      DETS = %w[der die das den dem des ein eine einen einem einer eines].freeze
      NUMBERS = %w[eins zwei drei vier fünf sechs sieben acht neun zehn elf zwölf halb].freeze

      # "Was für ein schöner Tag!": "was für" asks "what kind of", it is no preposition; the case comes from the phrase's role in the
      # sentence (here Nominativ), so a preposition gap is wrong (owner, 2026-12-20: "why is für suddenly Nominativ")
      def self.was_fuer?(before, prep) = prep.to_s.downcase == "für" && before.to_s.strip.match?(/(\A|\s)[Ww]as\z/)

      def self.two_phrases?(rest)
        words = Array(rest).map { |w| w.to_s.downcase }
        return true if words.count { |w| DETS.include?(w) } >= 2

        words.each_cons(2).any? { |a, b| (NUMBERS.include?(a) || a.match?(/\A\d+\z/)) && DETS.include?(b) }
      end

      def rows
        return [] unless @file.exist?

        @file.each_line.filter_map do |l|
          next if l.start_with?("#")

          id, kind, before, prep, phrase, after, kase, alt = l.chomp("\n").split("\t", 8)
          next unless WHY.key?(kind) && prep.to_s.strip.present? && before.to_s.strip.present?

          { id: id, kind: kind, before: before, prep: prep.downcase, rest: phrase.to_s.split, after: after.to_s,
            case: kase.to_s.presence_in(Grammar::Data::CASES).to_s, alt: alt.to_s.strip }
        end
      end

      def gap(row)
        g = { "type" => "prep", "kind" => row[:kind], "prep" => row[:prep], "case" => row[:case] }
        g["rest"] = row[:rest] unless row[:rest].empty?
        answer = ([ row[:prep] ] + row[:rest]).join(" ")
        alts = [ row[:alt].presence, *PrepEquivalents.alternatives(row[:kind], answer, sentence: "#{row[:before]} #{row[:after]}") ].compact.uniq
        g["alts"] = alts unless alts.empty?
        g
      end

      def candidate(row)
        g = gap(row)
        inflected = @reg.inflector.inflect(g, trap: false)
        codes = inflected.facets.map { |f| @reg.taxonomy.classify!(f) }.uniq
        Candidate.new(sentence_before: row[:before], sentence_after: row[:after], gap: g, claimed_answers: inflected.variants,
                      trigger: { "kind" => "construction", "id" => "praep_#{row[:kind]}", "text_de" => WHY.fetch(row[:kind]).call(inflected.variants.first) },
                      lemmas: [], frame_id: "tatoeba:#{row[:id]}:pp", claimed_rc_codes: codes, number_cue: { "kind" => "fixed" },
                      cefr: CEFR.fetch(row[:kind]), domain: "alltag", register: "neutral", claimed_primary: codes.first, source_meta: { "tatoeba" => row[:id] })
      end

      def import!(limit: nil, out: nil)
        res = Result.new(read: 0, created: 0, existing: 0, rejected: Hash.new(0))
        existing = ::Exercise.where(source: "corpus").where("source_ref LIKE ?", "tatoeba:%:pp").pluck(:source_ref).to_set
        view = Content::PoolView.new
        rows.each do |row|
          break if limit && res.created >= limit

          res.read += 1
          ref = "tatoeba:#{row[:id]}:pp"
          if existing.include?(ref)
            res.existing += 1
            next
          end
          if self.class.was_fuer?(row[:before], row[:prep])
            res.rejected["was_fuer"] += 1
            next
          end
          if self.class.two_phrases?(row[:rest])
            res.rejected["two_phrases"] += 1
            next
          end
          if PrepEquivalents.ambiguous_place?(row[:kind], ([ row[:prep] ] + row[:rest]).join(" "))
            res.rejected["ambiguous_place"] += 1
            next
          end
          begin
            cand = candidate(row)
          rescue Grammar::GapSpec::Invalid, Grammar::InflectionError => e
            res.rejected["gap: #{e.message[0, 40]}"] += 1
            next
          end
          ctx = Validators::Context.new(registry: @reg, source: :corpus, view: view)
          report = Validators::Pipeline.run(cand, ctx)
          unless report.ok?
            res.rejected[report.reason.to_s] += 1
            next
          end
          begin
            Pool.insert!(cand, report, source: :corpus, source_ref: ref, spec: { "tatoeba" => row[:id] }, unverified: true,
                         extra_results: { "verified" => false, "source" => "corpus", "license" => "CC BY 2.0 FR", "tatoeba_id" => row[:id] })
            res.created += 1
            existing << ref
            out&.call("#{cand.sentence_before} [#{inflected_answer(cand)}]#{cand.sentence_after}")
          rescue Pool::Duplicate
            res.rejected["duplicate"] += 1
          end
        end
        res
      end

      private

      def inflected_answer(cand) = Array(cand.claimed_answers).first
    end
  end
end
