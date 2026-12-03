module Grammar
  # Enumerates the concrete gap shapes a frame allows (used for rule-context coverage and by the mock generator).
  module GapEnumerator
    # all six possessives (2026-12-03: generated sentences only ever had "mein", so "unser"/"euer" with their own endings — euer -> eure,
    # euren — were hardly ever practised); the representative enumeration (coverage checks) keeps the first of each list
    DET_LEMMAS = { "poss" => %w[mein dein sein ihr unser euer], "dem" => %w[dieser jeder alle] }.freeze
    PLACEHOLDER_ADJ = "klein".freeze

    module_function

    # Nouns a np frame may use: explicit allow-list wins, else sem/cefr filter.
    def frame_nouns(frame, lexicon)
      gap = frame.gap
      nouns = if gap["nouns"]
        gap["nouns"].filter_map { |id| lexicon.noun(id) }
      else
        lexicon.nouns_by(sem: gap["noun_sem"], cefr_max: gap["noun_cefr_max"]).select { |n| (n.domains & frame.domains).any? }
      end
      # plural naturalness: a plural frame without an explicit plural cue in its text takes no individuating noun ("die Chefs", "die Sofas")
      nouns = nouns.reject(&:low_plural_affinity?) if gap["number"] == "pl" && !frame.plural_cue?
      nouns
    end

    # Yields every gap hash the frame can produce with a placeholder adjective (facets do not depend on which adjective).
    # representative: true collapses nouns with identical inflection behaviour, which is enough for rule-context coverage.
    def shapes(frame, registry, representative: false, adj_counts: nil)
      gap = frame.gap
      return pron_shapes(frame) if frame.pron?

      lexicon = registry.lexicon
      nouns = frame_nouns(frame, lexicon)
      nouns = nouns.uniq { |n| signature(n) } if representative
      adj_counts ||= representative ? Array(gap["adj_count"]).map { |c| [ c, 1 ].min }.uniq : Array(gap["adj_count"])
      out = []
      nouns.each do |noun|
        Array(gap["det"]).each do |dt|
          (representative ? Array(DET_LEMMAS[dt]&.first) : DET_LEMMAS[dt] || [ nil ]).then { |l| l.empty? ? [ nil ] : l }.each do |lem|
            adj_counts.each do |ac|
              det = { "type" => dt }
              det["lemma"] = lem if lem
              out << { "type" => "np", "case" => gap["case"], "number" => gap["number"], "det" => det, "adj" => [ PLACEHOLDER_ADJ ] * ac, "noun" => noun.id }
            end
          end
        end
      end
      out
    end

    def pron_shapes(frame)
      gap = frame.gap
      key, values = if gap["person"] then [ "person", Array(gap["person"]) ]
      elsif gap["gn"] then [ "gn", Array(gap["gn"]) ]
      else [ nil, [ nil ] ] # interrogative "wer", man, jemand: neither person nor gender
      end
      lemmas = gap["lemma"] ? Array(gap["lemma"]) : [ nil ]
      values.flat_map do |v|
        lemmas.map do |l|
          h = { "type" => "pron", "pron_type" => gap["pron_type"], "case" => gap["case"] }
          h[key] = v if key
          h["lemma"] = l if l
          h
        end
      end
    end

    def signature(noun)
      [ noun.gender, noun.plural_class, noun.n_decl, noun.singular_only, noun.gen_sg.map { |g| g.end_with?("s") }, noun.plural.to_s.end_with?("n", "s"), noun.overrides.keys ]
    end

    # Set of RC codes reachable from a frame (decision table over every producible facet).
    def rc_codes_for(frame, registry)
      inflector = registry.inflector
      taxonomy = registry.taxonomy
      codes = Set.new
      seen = {}
      shapes(frame, registry, representative: true).each do |g|
        res = begin
          inflector.inflect(g, trap: false)
        rescue InflectionError
          next
        end
        res.facets.each do |f|
          codes << (seen[f] ||= taxonomy.classify(f))
        end
      end
      codes.delete(nil)
      codes
    end
  end
end
