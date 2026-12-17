module Content
  module Validators
    # 6. The Inflector is the source of truth: claimed answers must be a subset of the derived variants, the primary must
    # match, claimed rule-context tags must equal the derived ones, the trigger must exist and govern the gap case.
    class AnswerKey
      NAME = "answer_key".freeze

      def call(c, ctx)
        inflected = begin
          ctx.inflector.inflect(c.gap)
        rescue Grammar::InflectionError => e
          return Validators.fail!(NAME, "inflection_failed", message: e.message)
        end
        variants = inflected.variants
        if c.claimed_answers.any?
          unless (c.claimed_answers - variants).empty? && c.claimed_answers.first == variants.first
            return Validators.fail!(NAME, "answer_mismatch", claimed: c.claimed_answers, derived: variants)
          end
        end
        tags = begin
          ctx.inflector.rc_codes(inflected)
        rescue Grammar::DataError => e
          return Validators.fail!(NAME, "tag_unresolved", message: e.errors.first)
        end
        codes = tags[:codes]
        if c.claimed_rc_codes.any? && c.claimed_rc_codes.sort != codes.sort
          return Validators.fail!(NAME, "tag_mismatch", claimed: c.claimed_rc_codes, derived: codes)
        end
        problem = trigger_problem(c, ctx, locked: ctx.derived[:frame_locked])
        return Validators.fail!(NAME, "trigger_mismatch", message: problem) if problem

        if ctx.spec && !codes.include?(ctx.spec.primary_rc)
          return Validators.fail!(NAME, "off_target", wanted: ctx.spec.primary_rc, derived: codes)
        end

        primary = [ c.claimed_primary, ctx.spec&.primary_rc ].find { |p| p && codes.include?(p) } || codes.first
        frame_cefr = ctx.derived[:frame_cefr] || c.cefr
        ctx.derived.merge!(
          inflected: inflected, answers: variants, chips: inflected.chips, rc_codes: codes, by_token: tags[:by_token], primary_rc: primary,
          trap: inflected.trap ? true : false, head_lemma: inflected.head_lemma, token_info: inflected.token_info, gap: Grammar::GapSpec.parse(c.gap).to_h,
          tier: Tier.compute(chip_count: inflected.chips.size, trap: inflected.trap ? true : false, frame_cefr: frame_cefr),
          digest: Digest::SHA256.hexdigest(TextNormalizer.digest_text(c.sentence_before, variants.first, c.sentence_after)),
          # a word-order or preposition gap is told apart by its words too: "Ich ___." with other words is another exercise (corpus, 2026-12-17)
          text_digest: Pool.text_digest(c.sentence_before, c.sentence_after.to_s + gap_words_marker(c.gap))
        )
        Validators.pass(NAME)
      end

      private

      def gap_words_marker(gap)
        words = case gap["type"].to_s
                when "order" then Array(gap["words"])
                when "prep" then Array(gap["rest"])
                else []
                end
        words.empty? ? "" : " [#{words.map(&:downcase).sort.join(' ')}]"
      end

      # A conforming frame with case_locked: true is linguist-verified for its case (e.g. dative reflexives), so only the trigger's existence is checked.
      def trigger_problem(c, ctx, locked: false)
        kind = c.trigger["kind"]
        id = c.trigger["id"]
        kase = c.gap["case"]
        return nil if kase == "nom" && %w[verb adj construction].include?(kind) # a subject is not governed

        case kind
        when "verb"
          v = ctx.lexicon.verb(id)
          return "unknown verb #{id}" unless v
          return nil if locked

          "verb #{id} does not govern #{kase}" unless v.governs_case?(kase)
        when "prep"
          pr = ctx.lexicon.prep(id)
          return "unknown preposition #{id}" unless pr
          return nil if locked

          "preposition #{id} does not govern #{kase}" unless pr.governs_case?(kase)
        when "construction", "adj"
          nil
        else
          "unknown trigger kind #{kind}"
        end
      end
    end
  end
end
