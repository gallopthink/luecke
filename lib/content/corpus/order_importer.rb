module Content
  module Corpus
    # Word-order exercises from real Tatoeba sentences (data/order_corpus.tsv, built by script/grammar/order_corpus.py with spaCy part-of-speech
    # tags; owner, 2026-12-17: "240 is too little, pull more from the corpus"). Each line becomes an order gap: the learner puts the words of
    # the subordinate clause, question or main clause in order. Runs through the same validators as every corpus sentence (source "corpus",
    # CC BY 2.0 FR, attribution on /quellen). Idempotent: source_ref "tatoeba:<id>:wo".
    class OrderImporter
      FILE = Rails.root.join("data/order_corpus.tsv")
      CEFR = { "frage" => "A1", "v2" => "A2", "klammer" => "A2", "nicht" => "A2", "ns_konj" => "A2", "ns_w" => "B1", "ns_gruppe" => "B1",
               "relativ" => "B1", "zu_inf" => "B1", "mittelfeld" => "B1", "ersatzinf" => "B2", "ns_ersatz" => "C1",
               "ns_vorfeld" => "B1", "tekamolo" => "B2", "je_desto" => "B2", "verschachtelt" => "C1", "konditional" => "C1", "partizip" => "C2" }.freeze
      # data/order_corpus_hard.tsv (script/grammar/order_corpus_hard.py): B1 to C2 (owner, 2026-12-20: "this needs to go up to C2")
      HARD_FILE = Rails.root.join("data/order_corpus_hard.tsv")
      # "…, dass er hat kommen müssen": the subordinate-clause case of two infinitives is its own C1 rule (owner, 2026-12-31)
      NS_ERSATZ_SUB = %w[dass weil ob wenn obwohl als da nachdem bevor damit falls sodass während].freeze
      # gaps that open the sentence (the first word is written small, so its capital gives nothing away)
      OPENING = %w[konditional].freeze
      # the same explanations as the hand-written word-order sentences (script/grammar/order_seeds.py)
      WHY = {
        "ns_konj" => ->(w) { "Nach „#{w}“ steht das konjugierte Verb am Ende des Nebensatzes." },
        "ns_w" => ->(w) { "Eine indirekte Frage mit „#{w}“ ist ein Nebensatz: Das konjugierte Verb steht am Ende." },
        "ns_gruppe" => ->(w) { "Nebensatz mit „#{w}“: Das konjugierte Verb steht ganz am Ende, nach dem Infinitiv oder Partizip." },
        "v2" => ->(_) { "Steht etwas anderes am Satzanfang (Zeit, Ort, ein ganzer Nebensatz), kommt das Verb sofort danach, an zweiter Stelle. Das Subjekt folgt dem Verb." },
        "klammer" => ->(_) { "Das konjugierte Verb steht an zweiter Stelle, der zweite Teil (Vorsilbe, Infinitiv, Partizip) ganz am Ende." },
        "frage" => ->(_) { "Frage: Das Verb steht auf Platz 1. Mit „wann“, „wo“, „was“ steht das Verb auf Platz 2. Der zweite Teil vom Verb steht am Ende." },
        "nicht" => ->(_) { "„nicht“ steht nach dem Objekt und nach der Zeitangabe, aber vor dem zweiten Verbteil, vor Ort, Adjektiv und Präposition + Nomen." },
        "mittelfeld" => ->(_) { "Zwei Pronomen: Akkusativ vor Dativ (Ich gebe es dir). Zwei Nomen: Dativ vor Akkusativ (Ich gebe dem Kind das Buch). Pronomen vor Nomen (Ich gebe ihm das Buch)." },
        "relativ" => ->(_) { "Der Relativsatz ist ein Nebensatz: Das Relativpronomen steht vorne, das konjugierte Verb am Ende." },
        "zu_inf" => ->(_) { "zu + Infinitiv steht ganz am Ende; bei trennbaren Verben steht „zu“ in der Mitte (anzurufen)." },
        "ns_ersatz" => ->(_) { "dass ich habe absagen müssen: Im Nebensatz steht das Verb sonst am Ende. Mit zwei Infinitiven (absagen müssen) steht „haben“ aber vor ihnen. Im Alltag sagt man meistens: dass ich absagen musste." },
        "ersatzinf" => ->(_) { "Perfekt mit Modalverb: zwei Infinitive am Ende (kommen können). Im Nebensatz steht „haben“ vor den beiden Infinitiven." },
        "ns_vorfeld" => ->(_) { "Weil es regnet, bleibe ich zu Hause. Der ganze Nebensatz steht auf Platz 1. Darum kommt danach sofort das Verb (Platz 2), dann das Subjekt. Nicht: „…, ich bleibe zu Hause“." },
        "verschachtelt" => ->(_) { "…, dass der Mann, der dort steht, mein Nachbar ist. Der innere Satz (der dort steht) ist eingeschoben. Danach geht der äußere Nebensatz weiter, und sein Verb steht ganz am Ende." },
        "tekamolo" => ->(_) { "Ich fahre morgen mit dem Zug nach Berlin. In der Mitte: zuerst die Zeit (wann?), dann die Art (wie?), dann der Ort (wohin?): Te-Mo-Lo." },
        "je_desto" => ->(_) { "Je länger ich warte, desto nervöser werde ich. Nach „desto“ kommt der Komparativ, dann sofort das Verb, dann das Subjekt." },
        "konditional" => ->(_) { "Hätte ich Zeit, würde ich kommen. Eine Bedingung ohne „wenn“: Das Verb steht ganz vorne (Hätte ich Zeit = Wenn ich Zeit hätte)." },
        "partizip" => ->(_) { "die seit Jahren leer stehende Fabrik = die Fabrik, die seit Jahren leer steht. Alles, was zum Partizip gehört, steht zwischen Artikel und Partizip; das Partizip steht direkt vor dem Nomen." }
      }.freeze
      Result = Struct.new(:read, :created, :existing, :rejected, keyword_init: true) do
        def to_h = { read: read, created: created, existing: existing, rejected: rejected }
      end

      def initialize(registry: Grammar::Registry.current, file: FILE)
        @reg = registry
        @file = Pathname(file)
      end

      # "Wer glaubst du, dass gewinnen wird?": the question word belongs to the dass-clause, which then has no subject (or object) of
      # its own. Colloquial and regional at most, not standard German ("Wer, glaubst du, wird gewinnen?"); not taught (owner, 2026-12-19:
      # "this can't be correct German, there is no subject in the subordinate clause").
      WH_EXTRACTION = /\A(Wer|Wen|Wem|Was|Welche[nmrs]?)( genau)? (glaubst|glaubt|glauben|denkst|denkt|denken|dachtest|meinst|meint|meinen|willst|wollt|wollen|möchtest|möchtet|möchten|sagst|sagt|hoffst|hast|schlägst|verlangst|verlangen)\b/

      def self.wh_extraction?(before, words) = %w[dass ob].include?(Array(words).first.to_s.downcase) && before.to_s.match?(WH_EXTRACTION)

      def rows
        return [] unless @file.exist?

        @file.each_line.filter_map do |l|
          next if l.start_with?("#")

          id, kind, before, words, after = l.chomp("\n").split("\t", 5)
          next unless WHY.key?(kind) && words.to_s.strip.present?
          next if self.class.wh_extraction?(before, words.split)

          # a gap that opens the sentence gets a short lead, as yes/no questions do ("Kurze Frage:"): nothing of the sentence stands before it
          before = before.to_s.strip.empty? ? (OPENING.include?(kind) ? "Ohne „wenn“:" : "Kurze Frage:") : before.to_s # yes/no questions: the verb comes first, so nothing of the sentence stands before the gap
          kind = "ns_ersatz" if kind == "ersatzinf" && NS_ERSATZ_SUB.include?(before.to_s.split.last.to_s.downcase)
          { id: id, kind: kind, before: before, words: words.split, after: after.to_s }
        end
      end

      def candidate(row)
        gap = { "type" => "order", "kind" => row[:kind], "words" => row[:words] }
        inflected = @reg.inflector.inflect(gap, trap: false)
        codes = inflected.facets.map { |f| @reg.taxonomy.classify!(f) }.uniq
        Candidate.new(sentence_before: row[:before], sentence_after: row[:after], gap: gap, claimed_answers: inflected.variants,
                      trigger: { "kind" => "construction", "id" => "wortstellung_#{row[:kind]}", "text_de" => WHY.fetch(row[:kind]).call(row[:words].first.downcase) },
                      lemmas: [], frame_id: "tatoeba:#{row[:id]}:wo", claimed_rc_codes: codes, number_cue: { "kind" => "fixed" },
                      cefr: CEFR.fetch(row[:kind]), domain: "alltag", register: "neutral", claimed_primary: codes.first, source_meta: { "tatoeba" => row[:id] })
      end

      def import!(limit: nil, out: nil)
        res = Result.new(read: 0, created: 0, existing: 0, rejected: Hash.new(0))
        existing = ::Exercise.where(source: "corpus").where("source_ref LIKE ?", "tatoeba:%:wo").pluck(:source_ref).to_set
        view = Content::PoolView.new
        rows.each do |row|
          break if limit && res.created >= limit

          res.read += 1
          ref = "tatoeba:#{row[:id]}:wo"
          if existing.include?(ref)
            res.existing += 1
            next
          end
          cand = candidate(row)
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
            out&.call("#{cand.sentence_before} [#{row[:words].join(' ')}]#{cand.sentence_after}")
          rescue Pool::Duplicate
            res.rejected["duplicate"] += 1
          end
        end
        res
      end
    end
  end
end
