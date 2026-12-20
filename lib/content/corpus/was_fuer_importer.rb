module Content
  module Corpus
    # "Was für ein schöner Tag!": the preposition gaps of this kind were retired (für is no preposition there), and come back as noun-phrase
    # gaps after "Was für" (owner, 2026-12-20: "they should be part of the training … just not sorted under preposition"). The case is the
    # phrase's own (stored with the old gap); the explanation is Content::WasFuer (Exercise#trigger_text_de).
    class WasFuerImporter
      Result = Struct.new(:created, :rejected, keyword_init: true)

      def initialize(registry: Grammar::Registry.current) = @reg = registry

      def import!
        res = Result.new(created: 0, rejected: Hash.new(0))
        view = Content::PoolView.new
        Exercise.where(source: "corpus", status: "retired").where("source_ref LIKE ?", "tatoeba:%:pp").find_each do |old|
          next unless PrepImporter.was_fuer?(old.sentence_before, Array(old.answers).first.to_s.split.first)

          cand = candidate(old, Array(old.answers).first.to_s.split.drop(1)) or (res.rejected["unparsed"] += 1; next)
          # the retired preposition row holds the same sentence: free its digest and key so the noun-phrase version can take them
          old.update_columns(normalized_digest: "#{old.normalized_digest}:pp-retired", sentence_key: (old.sentence_key && "#{old.sentence_key}:pp-retired")) unless old.normalized_digest.to_s.end_with?(":pp-retired")
          report = Validators::Pipeline.run(cand, Validators::Context.new(registry: @reg, source: :corpus, view: view))
          (res.rejected[report.reason.to_s] += 1; next) unless report.ok?
          Pool.insert!(cand, report, source: :corpus, source_ref: old.source_ref.sub(/:pp\z/, ":wf"), spec: { "tatoeba" => old.source_ref.split(":")[1] },
                       unverified: true, extra_results: { "verified" => false, "source" => "corpus", "license" => "CC BY 2.0 FR" })
          res.created += 1
        rescue Pool::Duplicate
          res.rejected["duplicate"] += 1
        rescue Grammar::GapSpec::Invalid, Grammar::InflectionError => e
          res.rejected["gap: #{e.message[0, 40]}"] += 1
        end
        res
      end

      private

      # [ein, prachtvoller, Tag] -> np gap: indefinite article, adjectives by their stem, the noun
      def candidate(old, words)
        return nil unless words.size.between?(2, 4) && words.first.to_s.downcase.start_with?("ein")

        noun = @reg.lexicon.noun(words.last) or return nil
        adjs = words[1..-2].map { |w| w.sub(/(es|er|en|em|e)\z/, "") }
        g = { "type" => "np", "case" => old.gap["case"].presence || "nom", "number" => "sg", "det" => { "type" => "indef" }, "adj" => adjs, "noun" => noun.lemma }
        inflected = @reg.inflector.inflect(g, trap: false)
        return nil unless inflected.variants.first == words.join(" ")

        codes = inflected.facets.map { |f| @reg.taxonomy.classify!(f) }.uniq
        Candidate.new(sentence_before: "#{old.sentence_before} für", sentence_after: old.sentence_after, gap: g, claimed_answers: inflected.variants,
                      trigger: { "kind" => "construction", "id" => "was_fuer", "text_de" => Content::WasFuer.why(g["case"], inflected.variants.first) },
                      lemmas: [ noun.lemma ], frame_id: old.source_ref.sub(/:pp\z/, ":wf"), claimed_rc_codes: codes, number_cue: { "kind" => "label", "forces" => "sg" },
                      cefr: "B1", domain: "alltag", register: "neutral", claimed_primary: codes.first, source_meta: { "tatoeba" => old.source_ref.split(":")[1] })
      end
    end
  end
end
