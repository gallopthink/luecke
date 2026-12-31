module Content
  module Validators
    # 1. JSON shape, exactly one gap, lengths (A1 sentence <= 15 words, AC-30).
    class Schema
      NAME = "schema".freeze
      MAX_CHARS = 280

      # A gap that opens the sentence ("___, würde ich kommen.") has nothing before it; a lead like "Ohne „wenn“:" gave the task away
      # (owner, 2026-12-31: "this is part of the exercise, to figure it out")
      def opening_gap?(c)
        c.gap.is_a?(Hash) && c.gap["type"] == "order" && Content::Corpus::OrderImporter::OPENING.include?(c.gap["kind"].to_s)
      end

      def call(c, ctx)
        return bad("not_a_candidate") unless c.is_a?(Candidate)
        return bad("sentence_before") unless c.sentence_before.is_a?(String) && (!c.sentence_before.strip.empty? || opening_gap?(c))
        return bad("sentence_after") unless c.sentence_after.is_a?(String)
        return bad("gap_marker") if c.sentence_before.include?("___") || c.sentence_after.include?("___")
        return bad("control_chars") if (c.sentence_before + c.sentence_after).match?(/[\n\r\t]/)
        return bad("too_long") if c.sentence_with_gap.length > MAX_CHARS
        return bad("gap") unless c.gap.is_a?(Hash)

        begin
          Grammar::GapSpec.parse(c.gap)
        rescue Grammar::GapSpec::Invalid => e
          return bad("gap", message: e.message)
        end
        return bad("claimed_answers") unless c.claimed_answers.is_a?(Array) && c.claimed_answers.all? { |a| a.is_a?(String) && !a.strip.empty? }
        return bad("lemmas") unless c.lemmas.is_a?(Array) && c.lemmas.all? { |l| l.is_a?(String) }
        return bad("cefr") unless Grammar::Data::CEFR.include?(c.cefr)
        return bad("register") if c.register && !Grammar::Data::REGISTERS.include?(c.register)
        return bad("domain") if c.domain && ctx.registry.topics.domain(c.domain).nil?
        return bad("trigger") unless c.trigger.is_a?(Hash) && c.trigger["kind"].to_s != "" && c.trigger["id"].to_s != ""

        words = c.sentence_with_gap.split.size
        limits = ctx.settings.dig(:max_sentence_words) || {}
        limit = limits[c.cefr] || limits[c.cefr.to_sym] || limits[:default] || 28
        return bad("sentence_too_long", words: words, limit: limit) if words > limit

        Validators.pass(NAME)
      end

      private

      def bad(reason, **d) = Validators.fail!(NAME, "schema_#{reason}", **d)
    end
  end
end
