module Content
  module Validators
    # 8. Exact digest, the same visible text with another gap answer (duplicate_text), then near-duplicates inside the primary rule-context (AC-22).
    class Dedup
      NAME = "dedup".freeze
      SAME_PHRASE_CORPUS = 4
      SAME_PHRASE_CORPUS_PREP = 25

      def call(c, ctx)
        d = ctx.derived
        return Validators.fail!(NAME, "duplicate") if ctx.view.digest?(d[:digest])
        # One visible sentence, one answer: the same text with the gap in the same place never enters a rule-context twice (QA D-5). The first stays.
        return Validators.fail!(NAME, "duplicate_text") if ctx.view.text_digest?(d[:text_digest], d[:primary_rc])

        full = c.sentence_with(d[:answers].first)
        th = { jaccard: ctx.settings[:jaccard], trigram_dice: ctx.settings[:trigram_dice] }
        # Real-world sentences (corpus) are different contexts for the same phrase: the same frame/noun/answer may appear up to SAME_PHRASE_CORPUS times.
        same_phrase = 0
        # A preposition gap is about the sentence around it: "nach Hause" or "darüber" may come back in many real sentences.
        limit = ctx.source == :corpus ? (c.gap["type"].to_s == "prep" ? SAME_PHRASE_CORPUS_PREP : SAME_PHRASE_CORPUS) : 1
        ctx.view.items_for_rc(d[:primary_rc]).each do |item|
          return Validators.fail!(NAME, "near_duplicate", of: item[:text]) if Similarity.near_duplicate?(full, item[:text], th)
          if item[:frame_id] == d[:frame_id] && item[:head_lemma] == d[:head_lemma] && item[:answer] == d[:answers].first
            same_phrase += 1
            return Validators.fail!(NAME, "same_frame_lemma_answer", of: item[:text]) if same_phrase >= limit
          end
        end
        Validators.pass(NAME)
      end
    end
  end
end
