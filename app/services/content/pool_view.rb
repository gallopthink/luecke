module Content
  # The database-backed answer to the pool questions the Dedup, Cliche and FrameQuota validators ask.
  class PoolView
    LIVE = %w[candidate active flagged].freeze
    WINDOW = 400

    def digest?(digest) = ::Exercise.exists?(normalized_digest: digest)

    # The same visible sentence never enters one rule-context twice (QA D-5). The same text under another primary rule-context
    # (a frame without free slots reads identically for ART.NOM.N.DEF and ART.NOM.M.DEF) is allowed: the selector keeps a learner
    # from seeing one text twice inside the no-repeat window. Without `rc_code` the check is pool-wide.
    def text_digest?(digest, rc_code = nil)
      return false if digest.blank?

      scope = ::Exercise.where(status: LIVE, text_digest: digest)
      scope = scope.where(primary_rule_context_id: ::RuleContext.where(code: rc_code).select(:id)) if rc_code
      scope.exists?
    end

    # Newest items first, limited: near-duplicate detection only needs the recent window.
    def items_for_rc(code)
      scope(code).where(status: LIVE).order(id: :desc).limit(WINDOW)
                 .pluck(:sentence_before, :sentence_after, :answers, :frame_id, :head_lemma, :lemmas).map do |before, after, answers, frame, head, lemmas|
        answer = Array(answers).first.to_s
        { text: [ before, answer, after ].reject(&:empty?).join(" "), frame_id: frame, head_lemma: head, answer: answer, lemmas: Array(lemmas) }
      end
    end

    def frame_counts(code) = scope(code).where(status: "active").group(:frame_id).count

    private

    def scope(code)
      rc_id = ::RuleContext.where(code: code).pick(:id)
      ::Exercise.where(primary_rule_context_id: rc_id || -1)
    end
  end
end
